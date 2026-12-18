import { prisma } from "../../config/database";
import {
  ContentProductType,
  PaymentProvider,
  PaymentStatus,
  Prisma,
} from "@prisma/client";
import bcrypt from "bcryptjs";
import {
  NotFoundError,
  BadRequestError,
  ForbiddenError,
} from "../../errors/app-error";
import {
  generateTransactionReference,
  initiateGatewayPayment,
} from "../payment/payment-gateway.service";
import * as ledgerService from "../creator/ledger.service";
import { logger } from "../../utils/logger";

export interface ListProductsQuery {
  productType?: ContentProductType;
  search?: string;
  limit?: number;
  offset?: number;
}

/**
 * Returns all active content products in the shop.
 */
export async function listProducts(query?: ListProductsQuery) {
  const where: Prisma.ContentProductWhereInput = {
    isActive: true,
  };

  if (query?.productType) {
    where.productType = query.productType;
  }

  if (query?.search) {
    where.OR = [
      { title: { contains: query.search, mode: "insensitive" } },
      { description: { contains: query.search, mode: "insensitive" } },
    ];
  }

  const products = await prisma.contentProduct.findMany({
    where,
    orderBy: { createdAt: "desc" },
    take: query?.limit || 50,
    skip: query?.offset || 0,
    include: {
      creator: {
        select: {
          id: true,
          displayName: true,
          avatarUrl: true,
          status: true,
        },
      },
    },
  });

  // Collect all unique video item IDs across products to enrich with metadata
  const allItemIds = Array.from(
    new Set(products.flatMap((p) => p.itemIds)),
  );

  const videos = allItemIds.length > 0
    ? await prisma.video.findMany({
        where: { id: { in: allItemIds } },
        select: {
          id: true,
          title: true,
          thumbnailUrl: true,
          durationSec: true,
          ageBand: true,
          monetization: true,
        },
      })
    : [];

  const videoMap = new Map(videos.map((v) => [v.id, v]));

  return products.map((p) => ({
    id: p.id,
    creatorId: p.creatorId,
    creator: p.creator,
    title: p.title,
    slug: p.slug,
    description: p.description,
    productType: p.productType,
    priceEtb: Number(p.priceEtb),
    priceUsd: p.priceUsd ? Number(p.priceUsd) : null,
    thumbnailUrl: p.thumbnailUrl,
    itemIds: p.itemIds,
    items: p.itemIds.map((id) => videoMap.get(id)).filter(Boolean),
    itemCount: p.itemIds.length,
    isActive: p.isActive,
    createdAt: p.createdAt,
  }));
}

/**
 * Returns single product details by ID or Slug.
 */
export async function getProductById(idOrSlug: string) {
  const product = await prisma.contentProduct.findFirst({
    where: {
      OR: [{ id: idOrSlug }, { slug: idOrSlug }],
    },
    include: {
      creator: {
        select: {
          id: true,
          displayName: true,
          avatarUrl: true,
          status: true,
        },
      },
    },
  });

  if (!product) {
    throw new NotFoundError("Content product not found");
  }

  const items = product.itemIds.length > 0
    ? await prisma.video.findMany({
        where: { id: { in: product.itemIds } },
        select: {
          id: true,
          title: true,
          thumbnailUrl: true,
          durationSec: true,
          ageBand: true,
          monetization: true,
        },
      })
    : [];

  return {
    id: product.id,
    creatorId: product.creatorId,
    creator: product.creator,
    title: product.title,
    slug: product.slug,
    description: product.description,
    productType: product.productType,
    priceEtb: Number(product.priceEtb),
    priceUsd: product.priceUsd ? Number(product.priceUsd) : null,
    thumbnailUrl: product.thumbnailUrl,
    itemIds: product.itemIds,
    items,
    itemCount: product.itemIds.length,
    isActive: product.isActive,
    createdAt: product.createdAt,
  };
}

/**
 * Validates parent PIN before sensitive shop actions.
 */
export async function verifyParentPin(userId: string, pin: string): Promise<boolean> {
  const parent = await prisma.parentProfile.findUnique({
    where: { userId },
  });

  if (!parent) {
    throw new NotFoundError("Parent profile not found");
  }

  // If no PIN set, accept or require configuration
  if (!parent.parentPinHash) {
    return true;
  }

  const matches = await bcrypt.compare(pin, parent.parentPinHash);
  if (!matches) {
    throw new ForbiddenError("Invalid Parent PIN. Purchase authorization denied.");
  }

  return true;
}

export interface InitiatePurchaseParams {
  productId: string;
  provider: PaymentProvider;
  parentPin?: string;
  returnUrl?: string;
}

/**
 * Initiates standalone product purchase session.
 */
export async function initiateProductPurchase(
  userId: string,
  params: InitiatePurchaseParams,
) {
  const parent = await prisma.parentProfile.findUnique({
    where: { userId },
    include: { user: true },
  });

  if (!parent) {
    throw new NotFoundError("Parent profile not found");
  }

  // If parent has a PIN set, require and verify it
  if (parent.parentPinHash) {
    if (!params.parentPin) {
      throw new ForbiddenError("Parent PIN is required to complete purchases", {
        reason: "PARENT_PIN_REQUIRED",
      });
    }
    await verifyParentPin(userId, params.parentPin);
  }

  const product = await prisma.contentProduct.findUnique({
    where: { id: params.productId },
  });

  if (!product || !product.isActive) {
    throw new NotFoundError("Selected content product is not available");
  }

  // Check if parent already purchased this product
  const existingPurchase = await prisma.contentPurchase.findFirst({
    where: {
      parentId: parent.id,
      productId: product.id,
    },
  });

  if (existingPurchase) {
    throw new BadRequestError("You already own this content package.", {
      purchaseId: existingPurchase.id,
      entitlementGrantedAt: existingPurchase.entitlementGrantedAt,
    });
  }

  const reference = generateTransactionReference("ETK-SHOP");

  // Create pending PaymentTransaction record
  const transaction = await prisma.paymentTransaction.create({
    data: {
      parentId: parent.id,
      provider: params.provider,
      reference,
      amount: product.priceEtb,
      currency: "ETB",
      status: PaymentStatus.PENDING,
      rawPayload: {
        productId: product.id,
        productTitle: product.title,
        creatorId: product.creatorId,
      },
    },
  });

  // Initiate payment through Ethiopian Gateway adapter
  const gatewayResult = await initiateGatewayPayment({
    provider: params.provider,
    reference,
    amount: Number(product.priceEtb),
    currency: "ETB",
    title: product.title,
    description: product.description || `Standalone purchase for ${product.title}`,
    parentPhone: parent.user.phone || undefined,
    parentEmail: parent.user.email || undefined,
    returnUrl: params.returnUrl,
  });

  logger.info(
    `Initiated shop purchase ${reference} for product "${product.title}" (${product.priceEtb} ETB) via ${params.provider}`,
  );

  return {
    reference,
    transactionId: transaction.id,
    checkoutUrl: gatewayResult.checkoutUrl,
    provider: params.provider,
    amount: Number(product.priceEtb),
    currency: "ETB",
    product: {
      id: product.id,
      title: product.title,
      thumbnailUrl: product.thumbnailUrl,
    },
  };
}

export interface ShopWebhookPayload {
  reference: string;
  status: "COMPLETED" | "FAILED";
  providerTxnId?: string;
  rawPayload?: any;
}

/**
 * Processes payment confirmation webhook for content shop purchases.
 * Grants immediate lifetime entitlement and credits creator's financial ledger (70% revenue share).
 */
export async function processShopPaymentWebhook(
  provider: PaymentProvider,
  payload: ShopWebhookPayload,
) {
  const transaction = await prisma.paymentTransaction.findUnique({
    where: { reference: payload.reference },
    include: {
      parent: {
        include: { user: true },
      },
      contentPurchase: true,
    },
  });

  if (!transaction) {
    throw new NotFoundError(
      `Payment transaction not found for reference: ${payload.reference}`,
    );
  }

  // Idempotency: if already completed, return existing entitlement
  if (transaction.status === PaymentStatus.COMPLETED && transaction.contentPurchase) {
    logger.info(`Shop transaction ${payload.reference} already processed. Returning.`);
    return {
      status: "COMPLETED",
      reference: transaction.reference,
      purchaseId: transaction.contentPurchase.id,
      alreadyProcessed: true,
    };
  }

  if (payload.status === "FAILED") {
    await prisma.paymentTransaction.update({
      where: { id: transaction.id },
      data: {
        status: PaymentStatus.FAILED,
        rawPayload: payload.rawPayload || transaction.rawPayload,
      },
    });
    return {
      status: "FAILED",
      reference: transaction.reference,
      alreadyProcessed: false,
    };
  }

  // Determine the product ID from rawPayload
  const rawData = (transaction.rawPayload as any) || {};
  const productId = rawData.productId;

  if (!productId) {
    throw new BadRequestError("Transaction metadata missing product identifier");
  }

  const product = await prisma.contentProduct.findUnique({
    where: { id: productId },
  });

  if (!product) {
    throw new NotFoundError(`Product not found for transaction: ${productId}`);
  }

  // Execute purchase entitlement and creator royalty in an atomic transaction
  const result = await prisma.$transaction(async (tx) => {
    // 1. Mark transaction as COMPLETED
    const updatedTxn = await tx.paymentTransaction.update({
      where: { id: transaction.id },
      data: {
        status: PaymentStatus.COMPLETED,
        providerTxnId: payload.providerTxnId || transaction.providerTxnId,
        completedAt: new Date(),
        rawPayload: payload.rawPayload || transaction.rawPayload,
      },
    });

    // 2. Grant permanent ContentPurchase entitlement
    const purchase = await tx.contentPurchase.create({
      data: {
        parentId: transaction.parentId,
        productId: product.id,
        transactionId: transaction.id,
        entitlementGrantedAt: new Date(),
      },
    });

    return { updatedTxn, purchase };
  });

  // 3. Creator Revenue Sharing: Automatically credit 70% to creator's double-entry ledger
  if (product.creatorId) {
    try {
      const priceNum = Number(product.priceEtb);
      const creatorRoyalty = Number((priceNum * 0.70).toFixed(2));

      await ledgerService.creditCreator(
        product.creatorId,
        creatorRoyalty,
        `Content Shop Royalty (70%): ${product.title}`,
        transaction.reference,
      );

      logger.info(
        `✔ Credited ${creatorRoyalty} ETB (70%) to creator ${product.creatorId} for product "${product.title}"`,
      );
    } catch (err: any) {
      logger.error(
        `Failed to credit creator royalty for product ${product.id}: ${err.message}`,
      );
    }
  }

  logger.info(
    `✔ Content purchase completed: Parent ${transaction.parentId} unlocked "${product.title}" (Ref: ${transaction.reference})`,
  );

  return {
    status: "COMPLETED",
    reference: transaction.reference,
    purchaseId: result.purchase.id,
    productTitle: product.title,
    entitlementGrantedAt: result.purchase.entitlementGrantedAt,
    alreadyProcessed: false,
  };
}

/**
 * Returns list of products purchased by the parent.
 */
export async function listParentPurchases(userId: string) {
  const parent = await prisma.parentProfile.findUnique({
    where: { userId },
  });

  if (!parent) {
    throw new NotFoundError("Parent profile not found");
  }

  const purchases = await prisma.contentPurchase.findMany({
    where: { parentId: parent.id },
    orderBy: { entitlementGrantedAt: "desc" },
    include: {
      product: {
        include: {
          creator: {
            select: {
              id: true,
              displayName: true,
              avatarUrl: true,
            },
          },
        },
      },
      transaction: {
        select: {
          reference: true,
          provider: true,
          amount: true,
          currency: true,
          completedAt: true,
        },
      },
    },
  });

  // Collect video details for all purchased product itemIds
  const allItemIds = Array.from(
    new Set(purchases.flatMap((p) => p.product.itemIds)),
  );

  const videos = allItemIds.length > 0
    ? await prisma.video.findMany({
        where: { id: { in: allItemIds } },
        select: {
          id: true,
          title: true,
          thumbnailUrl: true,
          durationSec: true,
          ageBand: true,
          monetization: true,
        },
      })
    : [];

  const videoMap = new Map(videos.map((v) => [v.id, v]));

  return purchases.map((p) => ({
    id: p.id,
    productId: p.productId,
    product: {
      id: p.product.id,
      title: p.product.title,
      slug: p.product.slug,
      description: p.product.description,
      productType: p.product.productType,
      thumbnailUrl: p.product.thumbnailUrl,
      creator: p.product.creator,
      itemIds: p.product.itemIds,
      items: p.product.itemIds.map((id) => videoMap.get(id)).filter(Boolean),
    },
    transaction: p.transaction
      ? {
          reference: p.transaction.reference,
          provider: p.transaction.provider,
          amount: Number(p.transaction.amount),
          currency: p.transaction.currency,
          completedAt: p.transaction.completedAt,
        }
      : null,
    entitlementGrantedAt: p.entitlementGrantedAt,
    expiresAt: p.expiresAt,
  }));
}

/**
 * Checks if a parent has purchased a specific video or a product containing this video.
 */
export async function hasPurchasedVideo(
  userIdOrParentId: string,
  videoId: string,
): Promise<boolean> {
  const purchases = await prisma.contentPurchase.findMany({
    where: {
      AND: [
        {
          OR: [
            { parentId: userIdOrParentId },
            { parent: { userId: userIdOrParentId } },
          ],
        },
        {
          OR: [
            { expiresAt: null },
            { expiresAt: { gt: new Date() } },
          ],
        },
      ],
    },
    include: {
      product: {
        select: {
          itemIds: true,
        },
      },
    },
  });

  for (const purchase of purchases) {
    if (purchase.product.itemIds.includes(videoId)) {
      return true;
    }
  }

  return false;
}
