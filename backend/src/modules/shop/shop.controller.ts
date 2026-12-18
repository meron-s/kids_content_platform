import { Request, Response, NextFunction } from "express";
import * as shopService from "./shop.service";
import { formatSuccessResponse } from "../../utils/response";
import { BadRequestError } from "../../errors/app-error";
import { ContentProductType, PaymentProvider } from "@prisma/client";

/**
 * Lists available content products in the marketplace.
 */
export async function listProductsHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const productType = req.query.productType as ContentProductType | undefined;
    const search = req.query.search as string | undefined;
    const limit = req.query.limit ? parseInt(req.query.limit as string, 10) : undefined;
    const offset = req.query.offset ? parseInt(req.query.offset as string, 10) : undefined;

    const products = await shopService.listProducts({
      productType,
      search,
      limit,
      offset,
    });

    res
      .status(200)
      .json(formatSuccessResponse(products, "Content products retrieved successfully"));
  } catch (error) {
    next(error);
  }
}

/**
 * Returns single product details.
 */
export async function getProductHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const { id } = req.params;
    const product = await shopService.getProductById(id);

    res
      .status(200)
      .json(formatSuccessResponse(product, "Product details retrieved successfully"));
  } catch (error) {
    next(error);
  }
}

/**
 * Verifies parent PIN before checkout challenge.
 */
export async function verifyPinHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const userId = (req as any).user?.id;
    const { pin } = req.body;

    if (!pin) {
      throw new BadRequestError("PIN is required");
    }

    const isValid = await shopService.verifyParentPin(userId, pin);
    res
      .status(200)
      .json(formatSuccessResponse({ valid: isValid }, "Parent PIN verified successfully"));
  } catch (error) {
    next(error);
  }
}

/**
 * Initiates product checkout session.
 */
export async function initiatePurchaseHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const userId = (req as any).user?.id;
    const { productId, provider, parentPin, returnUrl } = req.body;

    if (!productId) {
      throw new BadRequestError("productId is required");
    }

    let parsedProvider: PaymentProvider = PaymentProvider.CHAPA;
    if (provider) {
      const pUpper = provider.toString().toUpperCase().replace("-", "_");
      if (pUpper === "STRIPE") parsedProvider = PaymentProvider.STRIPE;
      else if (pUpper === "CHAPA") parsedProvider = PaymentProvider.CHAPA;
      else {
        throw new BadRequestError(`Unsupported payment provider: ${provider}. Allowed providers: CHAPA, STRIPE`);
      }
    }

    const session = await shopService.initiateProductPurchase(userId, {
      productId,
      provider: parsedProvider,
      parentPin,
      returnUrl,
    });

    res
      .status(200)
      .json(formatSuccessResponse(session, "Purchase session initiated successfully"));
  } catch (error) {
    next(error);
  }
}

/**
 * Returns list of products purchased by the logged-in parent.
 */
export async function listPurchasesHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const userId = (req as any).user?.id;
    const purchases = await shopService.listParentPurchases(userId);

    res
      .status(200)
      .json(formatSuccessResponse(purchases, "Purchased items retrieved successfully"));
  } catch (error) {
    next(error);
  }
}
