import { Request, Response, NextFunction } from "express";
import * as subscriptionService from "./subscription.service";
import { getPaymentSettings } from "../payment/payment-accounts.service";
import { formatSuccessResponse } from "../../utils/response";
import { PaymentProvider } from "@prisma/client";
import { prisma } from "../../config/database";
import { BadRequestError } from "../../errors/app-error";

export async function getPlans(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const rawCountry = (
      (req.headers["x-vercel-ip-country"] as string) ||
      (req.headers["cf-ipcountry"] as string) ||
      (req.headers["x-country-code"] as string) ||
      ""
    ).toUpperCase();

    // In Ethiopia if IP country is ET, or if Amharic/Ethiopian locale without another country
    const isEthiopia =
      rawCountry === "ET" ||
      (!rawCountry && (req.headers["accept-language"]?.toLowerCase().includes("am") ?? false));
    const detectedCountry = rawCountry || (isEthiopia ? "ET" : "US");

    const [plans, paymentAccounts] = await Promise.all([
      subscriptionService.listPlans(),
      getPaymentSettings(),
    ]);
    res.status(200).json({
      success: true,
      message: "Subscription plans retrieved",
      data: plans,
      meta: {
        detectedCountry,
        isEthiopia,
        defaultProvider: "TELEBIRR",
        paymentAccounts,
      },
    });
  } catch (error) {
    next(error);
  }
}

export async function getPaymentAccounts(
  _req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const accounts = await getPaymentSettings();
    res
      .status(200)
      .json(formatSuccessResponse(accounts, "Payment receiving accounts retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function verifyReceiptPayment(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const { planId, provider, imageBase64, methodId, methodName } = req.body || {};
    if (!planId || typeof planId !== "string") {
      throw new BadRequestError("planId is required");
    }
    if (!imageBase64 || typeof imageBase64 !== "string") {
      throw new BadRequestError("Payment screenshot imageBase64 is required");
    }

    const rawProvider = String(provider || "TELEBIRR").toUpperCase().replace("-", "_");
    const mappedProvider =
      rawProvider === "CBE" || rawProvider === "CBE_BIRR" || rawProvider === "CBEBIRR"
        ? PaymentProvider.CBE_BIRR
        : rawProvider === "TELEBIRR"
          ? PaymentProvider.TELEBIRR
          : rawProvider === "INTERNATIONAL"
            ? PaymentProvider.INTERNATIONAL
            : null;

    if (!mappedProvider) {
      throw new BadRequestError(
        "Invalid payment provider. Allowed: TELEBIRR, CBE_BIRR, INTERNATIONAL",
      );
    }

    const result = await subscriptionService.verifyReceiptAndActivateSubscription(
      req.user!.id,
      {
        planId,
        provider: mappedProvider,
        imageBase64,
        methodId: typeof methodId === "string" ? methodId : undefined,
        methodName: typeof methodName === "string" ? methodName : undefined,
      },
    );
    const message = (result as any)?.pendingAdminReview
      ? "Payment screenshot uploaded and submitted for verification"
      : "Payment receipt verified and subscription activated";
    res.status(200).json(formatSuccessResponse(result, message));
  } catch (error) {
    next(error);
  }
}

export async function createCheckout(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    /* Legacy Chapa & Stripe checkout initiation commented out in favor of Telebirr/CBE receipt verification via Links.et
    const { planId, provider, returnUrl } = req.body;
    if (!planId) {
      throw new BadRequestError("planId is required");
    }

    const selectedProvider = (provider as PaymentProvider) || PaymentProvider.CHAPA;
    if (selectedProvider !== PaymentProvider.CHAPA && selectedProvider !== PaymentProvider.STRIPE) {
      throw new BadRequestError(`Invalid payment provider: ${provider}. Allowed: CHAPA, STRIPE`);
    }

    const session = await subscriptionService.createCheckoutSession(
      req.user!.id,
      planId,
      selectedProvider,
      returnUrl,
    );
    res.status(200).json(formatSuccessResponse(session, "Checkout session initialized"));
    */
    void req;
    throw new BadRequestError(
      "Chapa and Stripe checkout are disabled. Please pay via Telebirr or CBE and upload your receipt screenshot.",
    );
  } catch (error) {
    next(error);
  }
}

export async function getMySubscription(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const sub = await subscriptionService.getUserSubscription(req.user!.id);
    res.status(200).json(formatSuccessResponse(sub, "Active subscription retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function cancelSubscription(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await subscriptionService.cancelSubscription(req.user!.id);
    res.status(200).json(formatSuccessResponse(result, result.message));
  } catch (error) {
    next(error);
  }
}

export async function updatePlan(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const { id } = req.params;
    const { name, description, priceEtb, priceUsd, trialDays, maxDevices, maxChildren, isActive } = req.body;

    const data: any = {};
    if (name !== undefined) data.name = name;
    if (description !== undefined) data.description = description;
    if (priceEtb !== undefined) data.priceEtb = Number(priceEtb);
    if (priceUsd !== undefined) data.priceUsd = Number(priceUsd);
    if (trialDays !== undefined) data.trialDays = Number(trialDays);
    if (maxDevices !== undefined) data.maxDevices = Number(maxDevices);
    if (maxChildren !== undefined) data.maxChildren = Number(maxChildren);
    if (isActive !== undefined) data.isActive = Boolean(isActive);

    const updated = await prisma.subscriptionPlan.update({
      where: { id },
      data,
    });

    res.status(200).json(formatSuccessResponse(updated, "Subscription plan updated successfully"));
  } catch (error) {
    next(error);
  }
}
