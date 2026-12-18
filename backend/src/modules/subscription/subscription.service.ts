import { prisma } from "../../config/database";
import {
  BillingInterval,
  PaymentProvider,
  PaymentStatus,
  SubscriptionStatus,
} from "@prisma/client";
import {
  NotFoundError,
  BadRequestError,
  ForbiddenError,
} from "../../errors/app-error";
import {
  generateTransactionReference,
  initiateGatewayPayment,
} from "../payment/payment-gateway.service";
import { verifyReceiptImageWithLinksEt } from "../payment/links-et.service";
import { getPaymentSettings } from "../payment/payment-accounts.service";
import * as storageService from "../../services/storage.service";
import { notifyAdmins } from "../notification/notification.service";
import { logger } from "../../utils/logger";

/**
 * Returns all available subscription plans.
 */
export async function listPlans() {
  const plans = await prisma.subscriptionPlan.findMany({
    where: {
      isActive: true,
      priceEtb: { gt: 0 },
      slug: { not: "free" },
    },
    orderBy: { priceEtb: "asc" },
  });

  return plans.map((p) => ({
    id: p.id,
    name: p.name,
    slug: p.slug,
    description: p.description,
    interval: p.interval,
    priceEtb: Number(p.priceEtb),
    priceUsd: p.priceUsd ? Number(p.priceUsd) : null,
    trialDays: p.trialDays,
    maxDevices: p.maxDevices,
    maxChildren: p.maxChildren,
    features: p.features,
    isActive: p.isActive,
  }));
}

/**
 * Creates a payment checkout session for a subscription plan.
 */
export async function createCheckoutSession(
  userId: string,
  planId: string,
  provider: PaymentProvider,
  returnUrl?: string,
) {
  const parent = await prisma.parentProfile.findUnique({
    where: { userId },
    include: { user: true },
  });
  if (!parent) {
    throw new NotFoundError("Parent profile not found for this account");
  }

  const plan = await prisma.subscriptionPlan.findUnique({
    where: { id: planId },
  });
  if (
    !plan ||
    !plan.isActive ||
    Number(plan.priceEtb) <= 0 ||
    plan.slug === "free"
  ) {
    throw new NotFoundError("Selected subscription plan is not available");
  }

  const reference = generateTransactionReference("ETK-SUB");
  const isStripe = provider === PaymentProvider.STRIPE;
  const currency = isStripe ? "USD" : "ETB";
  const amount = isStripe
    ? (plan.priceUsd ? Number(plan.priceUsd) : 4.99)
    : Number(plan.priceEtb);

  // Create PENDING transaction
  const transaction = await prisma.paymentTransaction.create({
    data: {
      parentId: parent.id,
      provider,
      reference,
      amount,
      currency,
      status: PaymentStatus.PENDING,
      rawPayload: { planId: plan.id, planSlug: plan.slug, interval: plan.interval },
    },
  });

  // Call gateway adapter
  const gatewayResult = await initiateGatewayPayment({
    provider,
    reference,
    amount,
    currency,
    title: `EthioKids ${plan.name}`,
    description: `${plan.interval} subscription plan for Ethio Kids`,
    parentPhone: parent.user.phone || undefined,
    parentEmail: parent.user.email || undefined,
    returnUrl,
  });

  if (gatewayResult.providerTxnId) {
    await prisma.paymentTransaction.update({
      where: { id: transaction.id },
      data: {
        providerTxnId: gatewayResult.providerTxnId,
        rawPayload: {
          planId: plan.id,
          planSlug: plan.slug,
          interval: plan.interval,
          gateway: gatewayResult.rawResponse,
        },
      },
    });
  }

  return {
    transactionId: transaction.id,
    reference: transaction.reference,
    checkoutUrl: gatewayResult.checkoutUrl,
    provider: gatewayResult.provider,
    amount: Number(plan.priceEtb),
    currency: "ETB",
    planName: plan.name,
    interval: plan.interval,
  };
}

/**
 * Idempotently processes payment confirmation webhook and activates subscription.
 */
export async function processPaymentWebhook(
  provider: PaymentProvider,
  payload: {
    reference: string;
    status: "COMPLETED" | "FAILED";
    providerTxnId?: string;
    rawPayload?: any;
  },
): Promise<{
  status: string;
  reference: string;
  alreadyProcessed?: boolean;
  subscriptionId?: string;
  planName?: string;
  endDate?: Date;
}> {
  let transaction = await prisma.paymentTransaction.findUnique({
    where: { reference: payload.reference },
    include: { parent: true },
  });

  if (!transaction && payload.providerTxnId) {
    transaction = await prisma.paymentTransaction.findFirst({
      where: {
        OR: [
          { providerTxnId: payload.providerTxnId },
          { providerTxnId: payload.reference },
          { reference: payload.providerTxnId },
        ],
      },
      include: { parent: true },
    });
  }

  if (!transaction) {
    throw new NotFoundError(`Transaction reference ${payload.reference} not found`);
  }

  // Idempotency: If already completed, exit cleanly
  if (transaction.status === PaymentStatus.COMPLETED) {
    logger.info(`Webhook idempotency: transaction ${payload.reference} was already completed`);
    return {
      status: "COMPLETED",
      alreadyProcessed: true,
      reference: transaction.reference,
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
    return { status: "FAILED", reference: transaction.reference };
  }

  // 1. Mark transaction COMPLETED
  const updatedTxn = await prisma.paymentTransaction.update({
    where: { id: transaction.id },
    data: {
      status: PaymentStatus.COMPLETED,
      completedAt: new Date(),
      providerTxnId: payload.providerTxnId || transaction.providerTxnId,
      rawPayload: payload.rawPayload || transaction.rawPayload,
    },
  });

  // 2. Resolve plan
  const rawMeta = (transaction.rawPayload as any) || {};
  const planId = rawMeta.planId;
  let plan = planId
    ? await prisma.subscriptionPlan.findUnique({ where: { id: planId } })
    : null;

  if (!plan) {
    // Fallback: match by price
    plan = await prisma.subscriptionPlan.findFirst({
      where: { priceEtb: transaction.amount, isActive: true },
    });
  }

  if (!plan) {
    // Default fallback to premium-monthly
    plan = await prisma.subscriptionPlan.findFirst({
      where: { slug: "premium-monthly" },
    });
  }

  if (!plan) {
    throw new BadRequestError("No matching subscription plan found for transaction");
  }

  return activateSubscriptionForPlan(transaction.parentId, plan, transaction.id, transaction.reference);
}

/**
 * Shared subscription activation / extension helper once a payment transaction is confirmed.
 */
export async function activateSubscriptionForPlan(
  parentId: string,
  plan: { id: string; name: string; interval: BillingInterval },
  transactionId: string,
  reference: string,
) {
  let durationMs = 30 * 24 * 3600 * 1000; // 30 days
  if (plan.interval === BillingInterval.QUARTERLY) {
    durationMs = 90 * 24 * 3600 * 1000;
  } else if (plan.interval === BillingInterval.ANNUAL) {
    durationMs = 365 * 24 * 3600 * 1000;
  }

  const now = new Date();
  const existingActive = await prisma.subscription.findFirst({
    where: {
      parentId,
      status: SubscriptionStatus.ACTIVE,
      endDate: { gt: now },
    },
    orderBy: { endDate: "desc" },
  });

  let startDate = now;
  let endDate = new Date(now.getTime() + durationMs);

  // If already active, extend existing subscription period
  if (existingActive) {
    startDate = existingActive.startDate;
    endDate = new Date(existingActive.endDate.getTime() + durationMs);
  }

  const subscription = await prisma.subscription.upsert({
    where: {
      id: existingActive?.id || "new-sub-placeholder",
    },
    update: {
      planId: plan.id,
      status: SubscriptionStatus.ACTIVE,
      endDate,
      autoRenew: true,
      cancelledAt: null,
    },
    create: {
      parentId,
      planId: plan.id,
      status: SubscriptionStatus.ACTIVE,
      startDate,
      endDate,
      autoRenew: true,
    },
  });

  // Link transaction to subscription
  await prisma.paymentTransaction.update({
    where: { id: transactionId },
    data: { subscriptionId: subscription.id },
  });

  logger.info(
    `✔ Subscription activated for parent ${parentId}: Plan "${plan.name}", valid until ${endDate.toISOString()}`,
  );

  return {
    status: "COMPLETED",
    reference,
    subscriptionId: subscription.id,
    planName: plan.name,
    endDate,
    alreadyProcessed: false,
  };
}

/**
 * Verifies a parent's Telebirr or CBE receipt screenshot via links.et and activates the plan.
 */
export async function verifyReceiptAndActivateSubscription(
  userId: string,
  input: {
    planId: string;
    provider: PaymentProvider;
    imageBase64: string;
    methodId?: string;
    methodName?: string;
  },
) {
  if (
    input.provider !== PaymentProvider.TELEBIRR &&
    input.provider !== PaymentProvider.CBE_BIRR &&
    input.provider !== PaymentProvider.INTERNATIONAL
  ) {
    throw new BadRequestError(
      "Only Telebirr, CBE, and International receipt submissions are supported.",
    );
  }

  const parent = await prisma.parentProfile.findUnique({
    where: { userId },
  });
  if (!parent) {
    throw new NotFoundError("Parent profile not found for this account");
  }

  const plan = await prisma.subscriptionPlan.findUnique({
    where: { id: input.planId },
  });
  if (!plan || !plan.isActive || Number(plan.priceEtb) <= 0 || plan.slug === "free") {
    throw new NotFoundError("Selected subscription plan is not available");
  }

  const paymentSettings = await getPaymentSettings();

  if (input.provider === PaymentProvider.INTERNATIONAL) {
    const intlMethods = paymentSettings.internationalAccounts || [];
    if (intlMethods.length === 0) {
      throw new BadRequestError(
        "International payment accounts are not configured by admin yet.",
      );
    }

    const selectedMethod =
      intlMethods.find(
        (m) =>
          (input.methodId && m.id === input.methodId) ||
          (input.methodName &&
            m.name.toLowerCase() === input.methodName.trim().toLowerCase()),
      ) || intlMethods[0];

    const reference = generateTransactionReference("ETK-INT");
    const storedReceipt = await persistReceiptScreenshot(reference, input.imageBase64);
    const amountUsd =
      plan.priceUsd !== null && plan.priceUsd !== undefined && Number(plan.priceUsd) > 0
        ? Number(plan.priceUsd)
        : Number(plan.priceEtb);
    const currency =
      plan.priceUsd !== null && plan.priceUsd !== undefined && Number(plan.priceUsd) > 0
        ? "USD"
        : "ETB";

    await prisma.paymentTransaction.create({
      data: {
        parentId: parent.id,
        provider: PaymentProvider.INTERNATIONAL,
        reference,
        providerTxnId: reference,
        amount: amountUsd,
        currency,
        status: PaymentStatus.PENDING,
        rawPayload: {
          planId: plan.id,
          planName: plan.name,
          planSlug: plan.slug,
          interval: plan.interval,
          paymentRegion: "INTERNATIONAL",
          methodId: selectedMethod.id,
          methodName: selectedMethod.name,
          accountNumber: selectedMethod.accountNumber,
          ...(storedReceipt.receiptImageUrl
            ? { receiptImageUrl: storedReceipt.receiptImageUrl }
            : {}),
          ...(storedReceipt.receiptStorageKey
            ? { receiptStorageKey: storedReceipt.receiptStorageKey }
            : {}),
          ...(storedReceipt.receiptDataUrl
            ? { receiptDataUrl: storedReceipt.receiptDataUrl }
            : {}),
        },
      },
    });

    await notifyAdmins({
      title: "New International Payment Receipt",
      message: `${parent.fullName} uploaded a ${selectedMethod.name} receipt for ${plan.name}.`,
      type: "PAYMENT_RECEIPT",
      entityType: "PaymentTransaction",
      entityId: reference,
    }).catch(() => {});

    const activeSubscription = await getUserSubscription(userId);
    return {
      status: "PENDING",
      pendingAdminReview: true,
      verified: false,
      reference,
      methodName: selectedMethod.name,
      subscription: activeSubscription,
    };
  }

  const isTelebirr = input.provider === PaymentProvider.TELEBIRR;
  const expectedAccount = isTelebirr
    ? paymentSettings.telebirrAccount
    : paymentSettings.cbeAccount;
  const expectedName = isTelebirr
    ? paymentSettings.telebirrAccountName
    : paymentSettings.cbeAccountName;

  if (!expectedAccount || expectedAccount.trim().length === 0) {
    throw new BadRequestError(
      `${isTelebirr ? "Telebirr" : "CBE"} receiving account is not configured by admin yet.`,
    );
  }

  const expectedAmount = Number(plan.priceEtb);
  const reference = generateTransactionReference("ETK-LNK");

  const storedReceipt = await persistReceiptScreenshot(reference, input.imageBase64);

  const recordFailedUpload = async (reason: string, receiptSource?: string, providerTxnId?: string) => {
    try {
      await prisma.paymentTransaction.create({
        data: {
          parentId: parent.id,
          provider: input.provider,
          reference,
          providerTxnId: providerTxnId || reference,
          amount: expectedAmount,
          currency: "ETB",
          status: PaymentStatus.FAILED,
          rawPayload: {
            planId: plan.id,
            planName: plan.name,
            planSlug: plan.slug,
            interval: plan.interval,
            verifiedVia: "links.et",
            ...(receiptSource ? { receiptSource } : {}),
            failureReason: reason,
            ...(storedReceipt.receiptImageUrl ? { receiptImageUrl: storedReceipt.receiptImageUrl } : {}),
            ...(storedReceipt.receiptStorageKey ? { receiptStorageKey: storedReceipt.receiptStorageKey } : {}),
            ...(storedReceipt.receiptDataUrl ? { receiptDataUrl: storedReceipt.receiptDataUrl } : {}),
          },
        },
      });
    } catch (logErr: any) {
      logger.warn(`[Subscription] Failed to log failed receipt upload: ${logErr?.message || logErr}`);
    }
  };

  let verification: Awaited<ReturnType<typeof verifyReceiptImageWithLinksEt>>;
  try {
    verification = await verifyReceiptImageWithLinksEt({
      imageBase64: input.imageBase64,
      provider: input.provider,
      expectedAccount,
      expectedName,
      expectedAmount,
    });
  } catch (verifyErr: any) {
    await recordFailedUpload(verifyErr?.message || "Verification failed");
    throw verifyErr;
  }

  if (verification.providerRef) {
    const existingTxn = await prisma.paymentTransaction.findFirst({
      where: {
        providerTxnId: verification.providerRef,
        status: PaymentStatus.COMPLETED,
      },
    });
    if (existingTxn) {
      const dupMessage = "This payment receipt has already been used for a subscription.";
      await recordFailedUpload(dupMessage, verification.receiptSource, `${verification.providerRef}-dup-${reference.slice(-6)}`);
      throw new BadRequestError(dupMessage);
    }
  }

  if (verification.checkedBefore) {
    const checkedMessage =
      "This payment receipt was already verified previously. Please upload a new payment receipt.";
    await recordFailedUpload(checkedMessage, verification.receiptSource);
    throw new BadRequestError(checkedMessage);
  }

  const transaction = await prisma.paymentTransaction.create({
    data: {
      parentId: parent.id,
      provider: input.provider,
      reference,
      providerTxnId: verification.providerRef || reference,
      amount: expectedAmount,
      currency: "ETB",
      status: PaymentStatus.COMPLETED,
      completedAt: new Date(),
      rawPayload: {
        planId: plan.id,
        planName: plan.name,
        planSlug: plan.slug,
        interval: plan.interval,
        verifiedVia: "links.et",
        receiptSource: verification.receiptSource,
        paidAmount: verification.paidAmount,
        ...(storedReceipt.receiptImageUrl ? { receiptImageUrl: storedReceipt.receiptImageUrl } : {}),
        ...(storedReceipt.receiptStorageKey ? { receiptStorageKey: storedReceipt.receiptStorageKey } : {}),
        ...(storedReceipt.receiptDataUrl ? { receiptDataUrl: storedReceipt.receiptDataUrl } : {}),
      },
    },
  });

  const activation = await activateSubscriptionForPlan(
    parent.id,
    plan,
    transaction.id,
    transaction.reference,
  );

  const activeSubscription = await getUserSubscription(userId);

  return {
    ...activation,
    verified: true,
    receiptSource: verification.receiptSource,
    subscription: activeSubscription,
  };
}

async function persistReceiptScreenshot(
  reference: string,
  rawImageBase64: string,
): Promise<{
  receiptImageUrl?: string;
  receiptStorageKey?: string;
  receiptDataUrl?: string;
}> {
  const trimmed = (rawImageBase64 || "").trim();
  if (!trimmed) return {};

  let mimeType = "image/jpeg";
  let cleanBase64 = trimmed;
  const headerMatch = /^data:(image\/[a-zA-Z0-9.+-]+);base64,(.+)$/s.exec(trimmed);
  if (headerMatch) {
    mimeType = headerMatch[1].toLowerCase();
    cleanBase64 = headerMatch[2].trim();
  } else if (trimmed.startsWith("iVBOR")) {
    mimeType = "image/png";
  } else if (trimmed.startsWith("UklGR")) {
    mimeType = "image/webp";
  }

  const ext = mimeType.includes("png") ? "png" : mimeType.includes("webp") ? "webp" : "jpg";
  const storageKey = `payment-receipts/${reference}.${ext}`;

  try {
    const buffer = Buffer.from(cleanBase64, "base64");
    if (buffer.length > 0) {
      const receiptImageUrl = await storageService.uploadBuffer(
        storageKey,
        buffer,
        mimeType,
      );
      return { receiptImageUrl, receiptStorageKey: storageKey };
    }
  } catch (err: any) {
    logger.warn(`[Subscription] Receipt object storage upload failed (${err?.message || err}); saving inline data fallback.`);
  }

  return {
    receiptDataUrl: `data:${mimeType};base64,${cleanBase64}`,
  };
}

/**
 * Returns parent's current active subscription status.
 */
export async function getUserSubscription(userId: string) {
  const parent = await prisma.parentProfile.findUnique({
    where: { userId },
  });
  if (!parent) {
    throw new NotFoundError("Parent profile not found");
  }

  const now = new Date();
  const subscription = await prisma.subscription.findFirst({
    where: {
      parentId: parent.id,
      status: SubscriptionStatus.ACTIVE,
      endDate: { gt: now },
    },
    include: { plan: true },
    orderBy: { endDate: "desc" },
  });

  if (!subscription) {
    return {
      hasActiveSubscription: false,
      subscription: null,
      daysRemaining: 0,
      status: "INACTIVE",
    };
  }

  const msRemaining = subscription.endDate.getTime() - now.getTime();
  const daysRemaining = Math.max(0, Math.ceil(msRemaining / (1000 * 3600 * 24)));

  return {
    hasActiveSubscription: true,
    subscription: {
      id: subscription.id,
      planName: subscription.plan.name,
      slug: subscription.plan.slug,
      interval: subscription.plan.interval,
      priceEtb: Number(subscription.plan.priceEtb),
      features: subscription.plan.features,
      startDate: subscription.startDate,
      endDate: subscription.endDate,
      autoRenew: subscription.autoRenew,
      status: subscription.status,
    },
    daysRemaining,
    status: subscription.status,
  };
}

/**
 * Cancels auto-renewal on user's active subscription.
 */
export async function cancelSubscription(userId: string) {
  const parent = await prisma.parentProfile.findUnique({
    where: { userId },
  });
  if (!parent) throw new NotFoundError("Parent profile not found");

  const subscription = await prisma.subscription.findFirst({
    where: {
      parentId: parent.id,
      status: SubscriptionStatus.ACTIVE,
    },
    orderBy: { endDate: "desc" },
  });
  if (!subscription) {
    throw new BadRequestError("No active subscription to cancel");
  }

  const updated = await prisma.subscription.update({
    where: { id: subscription.id },
    data: {
      autoRenew: false,
      cancelledAt: new Date(),
    },
  });

  return {
    message: "Subscription auto-renew has been cancelled. Access remains active until end of billing period.",
    endDate: updated.endDate,
  };
}

/**
 * Checks whether user has active subscription for playback entitlement.
 */
export async function hasActiveSubscription(userIdOrParentId: string): Promise<boolean> {
  const now = new Date();

  // Try finding by parentId or userId
  const sub = await prisma.subscription.findFirst({
    where: {
      OR: [
        { parentId: userIdOrParentId },
        { parent: { userId: userIdOrParentId } },
      ],
      status: SubscriptionStatus.ACTIVE,
      endDate: { gt: now },
    },
  });

  return Boolean(sub);
}
