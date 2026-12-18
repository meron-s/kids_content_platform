import crypto from "crypto";
import { PaymentProvider } from "@prisma/client";
import Stripe from "stripe";
import { env } from "../../config/env";
import { logger } from "../../utils/logger";
import { BadRequestError } from "../../errors/app-error";

export interface InitiatePaymentParams {
  provider: PaymentProvider;
  reference: string;
  amount: number;
  currency?: string;
  title: string;
  description?: string;
  parentPhone?: string;
  parentEmail?: string;
  returnUrl?: string;
}

export interface PaymentInitiationResult {
  reference: string;
  provider: PaymentProvider;
  checkoutUrl: string;
  providerTxnId?: string;
  amount: number;
  currency: string;
  rawResponse?: any;
}

let stripeClient: Stripe | null = null;
export function getStripeClient(): Stripe | null {
  const stripeSecretKey = env.STRIPE_SECRET_KEY || process.env.STRIPE_SECRET_KEY;
  if (!stripeSecretKey || stripeSecretKey.includes("test-placeholder")) {
    return null;
  }
  if (!stripeClient) {
    stripeClient = new Stripe(stripeSecretKey, {
      apiVersion: "2025-02-24.acacia" as any,
    });
  }
  return stripeClient;
}

/**
 * Generates an idempotent, collision-free transaction reference.
 */
export function generateTransactionReference(prefix: string = "ETK-SUB"): string {
  const timestamp = Date.now().toString(36).toUpperCase();
  const random = crypto.randomBytes(3).toString("hex").toUpperCase();
  return `${prefix}-${timestamp}-${random}`;
}

export function normalizeCustomerEmailForChapa(email?: string): string {
  const fallbackEmail = "bekalusisay2010@gmail.com";
  if (!email || typeof email !== "string") return fallbackEmail;
  const trimmed = email.trim().toLowerCase();
  const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
  if (!emailRegex.test(trimmed)) return fallbackEmail;
  if (
    trimmed.endsWith("@ethio-kids.com") ||
    trimmed.endsWith("@example.com") ||
    trimmed.endsWith("@test.com")
  ) {
    return fallbackEmail;
  }
  return trimmed;
}

export function normalizePhoneForChapa(phone?: string): string {
  if (!phone || typeof phone !== "string") return "0911000000";
  const clean = phone.replace(/[^\d+]/g, "").trim();
  if (clean.startsWith("+251")) return clean.replace("+", "");
  if (clean.startsWith("251")) return clean;
  if (clean.startsWith("0")) return clean;
  if (clean.startsWith("9") && clean.length === 9) return `0${clean}`;
  return clean || "0911000000";
}

/**
 * Initiates payment session with the chosen provider (Chapa, Stripe, Telebirr, CBE Birr).
 * Automatically uses live gateway when credentials are configured, with graceful fallback to simulator.
 */
export async function initiateGatewayPayment(
  params: InitiatePaymentParams,
): Promise<PaymentInitiationResult> {
  const currency = params.currency || (params.provider === PaymentProvider.STRIPE ? "USD" : "ETB");
  const appBaseUrl = (env.APP_BASE_URL || process.env.APP_BASE_URL || "https://ethio-kids.vercel.app").replace(/\/$/, "");
  const paymentsBase = `${appBaseUrl}/api/v1/payments`;

  switch (params.provider) {
    case PaymentProvider.TELEBIRR: {
      const checkoutUrl = `${paymentsBase}/simulator/telebirr?ref=${encodeURIComponent(params.reference)}&amount=${params.amount}&currency=${currency}`;
      return {
        reference: params.reference,
        provider: PaymentProvider.TELEBIRR,
        checkoutUrl,
        providerTxnId: `TB-${Date.now()}`,
        amount: params.amount,
        currency,
        rawResponse: { mode: "sandbox", provider: "TELEBIRR" },
      };
    }

    case PaymentProvider.CBE_BIRR: {
      const checkoutUrl = `${paymentsBase}/simulator/cbe-birr?ref=${encodeURIComponent(params.reference)}&amount=${params.amount}&currency=${currency}`;
      return {
        reference: params.reference,
        provider: PaymentProvider.CBE_BIRR,
        checkoutUrl,
        providerTxnId: `CBE-${Date.now()}`,
        amount: params.amount,
        currency,
        rawResponse: { mode: "sandbox", provider: "CBE_BIRR" },
      };
    }

    case PaymentProvider.CHAPA: {
      /* Legacy Chapa checkout integration commented out in favor of Telebirr / CBE Links.et receipt verification
      const chapaSecretKey = env.CHAPA_SECRET_KEY || process.env.CHAPA_SECRET_KEY;
      if (!chapaSecretKey || chapaSecretKey.includes("test-placeholder")) {
        throw new Error("CHAPA_SECRET_KEY is not configured on the server");
      }

      const email = normalizeCustomerEmailForChapa(params.parentEmail);
      const phone_number = normalizePhoneForChapa(params.parentPhone);
      const returnUrl = params.returnUrl || `${paymentsBase}/success?ref=${encodeURIComponent(params.reference)}&provider=CHAPA`;

      try {
        const response = await fetch("https://api.chapa.co/v1/transaction/initialize", {
          method: "POST",
          headers: {
            Authorization: `Bearer ${chapaSecretKey}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            amount: params.amount.toString(),
            currency: currency,
            email,
            first_name: "EthioKids",
            last_name: "Parent",
            phone_number,
            tx_ref: params.reference,
            callback_url: `${paymentsBase}/webhook/chapa`,
            return_url: returnUrl,
            "customization[title]": params.title,
            "customization[description]": params.description,
          }),
        });
        const data: any = await response.json();
        if (data && data.status === "success" && data.data?.checkout_url) {
          logger.info(`[Chapa Live Init] Created checkout for ref: ${params.reference}, url: ${data.data.checkout_url}`);
          return {
            reference: params.reference,
            provider: PaymentProvider.CHAPA,
            checkoutUrl: data.data.checkout_url,
            providerTxnId: data.data.transaction_id || params.reference,
            amount: params.amount,
            currency,
            rawResponse: data,
          };
        } else {
          const errDetail = JSON.stringify(data);
          logger.error(`[Chapa Init] Chapa API rejected payment initialization: ${errDetail}`);
          throw new Error(`Chapa initialization failed: ${data?.message || errDetail}`);
        }
      } catch (err: any) {
        logger.error(`[Chapa Init] Failed to communicate with Chapa API: ${err.message}`);
        throw err;
      }
      */
      throw new BadRequestError("Chapa payment integration is disabled. Please pay via Telebirr or CBE.");
    }

    case PaymentProvider.STRIPE: {
      /* Legacy Stripe checkout integration commented out in favor of Telebirr / CBE Links.et receipt verification
      const stripe = getStripeClient();
      const amountUsd = currency === "USD" ? params.amount : Math.max(1, Math.round(params.amount / 120));
      if (stripe) {
        try {
          const session = await stripe.checkout.sessions.create({
            line_items: [
              {
                price_data: {
                  currency: "usd",
                  product_data: {
                    name: params.title,
                    description: params.description || "Ethio Kids Family Subscription",
                  },
                  unit_amount: Math.round(amountUsd * 100),
                },
                quantity: 1,
              },
            ],
            mode: "payment",
            client_reference_id: params.reference,
            customer_email: params.parentEmail || "bekalusisay2010@gmail.com",
            success_url: params.returnUrl || `${paymentsBase}/success?ref=${encodeURIComponent(params.reference)}&provider=STRIPE`,
            cancel_url: `${paymentsBase}/cancel?ref=${encodeURIComponent(params.reference)}&provider=STRIPE`,
            metadata: {
              reference: params.reference,
            },
          } as any);

          if (session.url) {
            return {
              reference: params.reference,
              provider: PaymentProvider.STRIPE,
              checkoutUrl: session.url,
              providerTxnId: session.id,
              amount: amountUsd,
              currency: "USD",
              rawResponse: session,
            };
          }
        } catch (err: any) {
          logger.error(`[Stripe Checkout] Failed to create Stripe session: ${err.message}.`);
          throw new BadRequestError(`Stripe checkout initialization failed: ${err.message}`);
        }
      }
      throw new BadRequestError("Stripe gateway credentials are not configured");
      */
      throw new BadRequestError("Stripe payment integration is disabled. Please pay via Telebirr or CBE.");
    }

    default: {
      const checkoutUrl = `${paymentsBase}/simulator/generic?ref=${encodeURIComponent(params.reference)}&amount=${params.amount}&currency=${currency}`;
      return {
        reference: params.reference,
        provider: params.provider,
        checkoutUrl,
        providerTxnId: `TX-${Date.now()}`,
        amount: params.amount,
        currency,
      };
    }
  }
}

/**
 * Directly verifies a transaction with Chapa API.
 */
export async function verifyChapaTransaction(txRef: string): Promise<boolean> {
  /* Legacy Chapa verification commented out in favor of Links.et receipt verification
  const chapaSecretKey = env.CHAPA_SECRET_KEY || process.env.CHAPA_SECRET_KEY;
  if (!chapaSecretKey) return false;
  try {
    const res = await fetch(`https://api.chapa.co/v1/transaction/verify/${encodeURIComponent(txRef)}`, {
      method: "GET",
      headers: {
        Authorization: `Bearer ${chapaSecretKey}`,
      },
    });
    const data: any = await res.json();
    return data && data.status === "success" && data.data?.status === "success";
  } catch (err: any) {
    logger.error(`[Chapa Verify] Error verifying ${txRef}: ${err.message}`);
    return false;
  }
  */
  void txRef;
  return false;
}

/**
 * Directly verifies a transaction with Stripe API.
 */
export async function verifyStripeTransaction(
  reference: string,
  sessionId?: string,
): Promise<boolean> {
  /* Legacy Stripe verification commented out in favor of Links.et receipt verification
  const stripe = getStripeClient();
  if (!stripe) return false;
  try {
    if (sessionId && sessionId.startsWith("cs_")) {
      const session = await stripe.checkout.sessions.retrieve(sessionId);
      return session.payment_status === "paid" || session.status === "complete";
    }
    const sessions = await stripe.checkout.sessions.list({ limit: 20 });
    const match = sessions.data.find(
      (s) =>
        s.client_reference_id === reference ||
        s.metadata?.reference === reference,
    );
    if (match && (match.payment_status === "paid" || match.status === "complete")) {
      return true;
    }
    return false;
  } catch (err: any) {
    logger.warn(`[Stripe Verify] Error verifying ${reference}: ${err.message}`);
    return false;
  }
  */
  void reference;
  void sessionId;
  return false;
}

/**
 * Validates server-to-server webhook authenticity.
 */
export function verifyWebhookSignature(
  provider: PaymentProvider,
  payload: any,
  signatureHeader?: string,
): boolean {
  if (process.env.NODE_ENV !== "production") {
    return true;
  }

  const webhookSecret =
    env.CHAPA_WEBHOOK_SECRET ||
    process.env.CHAPA_WEBHOOK_SECRET ||
    env.CHAPA_SECRET_KEY ||
    process.env.CHAPA_SECRET_KEY ||
    process.env.PAYMENT_WEBHOOK_SECRET ||
    "ethio-kids-webhook-secret-key";

  if (provider === PaymentProvider.CHAPA) {
    if (!signatureHeader) return false;
    const computedHash = crypto
      .createHmac("sha256", webhookSecret)
      .update(typeof payload === "string" ? payload : JSON.stringify(payload))
      .digest("hex");
    return computedHash === signatureHeader;
  }

  return true;
}
