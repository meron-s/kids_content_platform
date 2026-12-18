import { Request, Response, NextFunction } from "express";
import { PaymentProvider, PaymentStatus } from "@prisma/client";
import { prisma } from "../../config/database";
import * as subscriptionService from "../subscription/subscription.service";
import * as shopService from "../shop/shop.service";
import {
  verifyWebhookSignature,
  verifyChapaTransaction,
  verifyStripeTransaction,
  getStripeClient,
} from "./payment-gateway.service";
import { formatSuccessResponse } from "../../utils/response";
import { BadRequestError, NotFoundError } from "../../errors/app-error";
import { logger } from "../../utils/logger";
import { env } from "../../config/env";

export function mapProviderString(providerStr: string): PaymentProvider {
  const normalized = providerStr.toUpperCase().replace("-", "_");
  if (normalized === "TELEBIRR") return PaymentProvider.TELEBIRR;
  if (normalized === "CBE_BIRR" || normalized === "CBEBIRR")
    return PaymentProvider.CBE_BIRR;
  if (normalized === "CHAPA") return PaymentProvider.CHAPA;
  if (normalized === "STRIPE") return PaymentProvider.STRIPE;
  if (normalized === "APPLE_IAP") return PaymentProvider.APPLE_IAP;
  if (normalized === "GOOGLE_PLAY") return PaymentProvider.GOOGLE_PLAY;
  throw new BadRequestError(`Unsupported payment provider: ${providerStr}`);
}

/**
 * Server-to-server webhook endpoint for all payment providers.
 */
export async function handleWebhook(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const provider = mapProviderString(req.params.provider);

    let reference =
      req.body.reference ||
      req.body.tx_ref ||
      req.body.outTradeNo ||
      req.body.orderId ||
      req.body.billReference;

    let isCompleted = false;
    let providerTxnId =
      req.body.transaction_id ||
      req.body.providerTxnId ||
      req.body.tradeNo ||
      req.body.reference;

    if (provider === PaymentProvider.STRIPE) {
      const stripe = getStripeClient();
      const sig = (req.headers["stripe-signature"] || req.headers["signature"]) as string;
      const webhookSecret = env.STRIPE_WEBHOOK_SECRET || process.env.STRIPE_WEBHOOK_SECRET;

      if (stripe && sig && webhookSecret) {
        try {
          const raw = (req as any).rawBody || JSON.stringify(req.body);
          const event = stripe.webhooks.constructEvent(raw, sig, webhookSecret);
          if (event.type === "checkout.session.completed") {
            const session = event.data.object as any;
            reference = session.client_reference_id || session.metadata?.reference;
            providerTxnId = session.id;
            isCompleted = session.payment_status === "paid";
          } else if (event.type === "payment_intent.succeeded") {
            const intent = event.data.object as any;
            reference = intent.metadata?.reference;
            providerTxnId = intent.id;
            isCompleted = true;
          }
        } catch (stripeErr: any) {
          logger.warn(`[Stripe Webhook] Signature verification failed: ${stripeErr.message}. Attempting direct Stripe API verification fallback...`);
          const fallbackRef = req.body?.reference || req.body?.tx_ref || reference;
          if (fallbackRef && (await verifyStripeTransaction(fallbackRef))) {
            reference = fallbackRef;
            isCompleted = true;
          } else {
            res.status(400).json({ error: "Invalid Stripe signature" });
            return;
          }
        }
      } else {
        // Dev/simulated Stripe webhook
        isCompleted = req.body.status === "COMPLETED" || req.body.status === "PAID";
      }
    } else if (provider === PaymentProvider.CHAPA) {
      const signature = (req.headers["x-chapa-signature"] ||
        req.headers["signature"]) as string | undefined;

      let isValid = verifyWebhookSignature(provider, (req as any).rawBody || req.body, signature);
      if (!isValid && reference) {
        isValid = await verifyChapaTransaction(reference);
      }

      if (!isValid && process.env.NODE_ENV === "production") {
        logger.warn(`Invalid Chapa signature or verification for ref: ${reference}`);
        res.status(401).json({ error: "Invalid webhook signature" });
        return;
      }

      const rawStatus = (req.body.status || "COMPLETED").toString().toUpperCase();
      isCompleted =
        rawStatus === "SUCCESS" ||
        rawStatus === "COMPLETED" ||
        rawStatus === "PAID" ||
        rawStatus === "200";
    } else {
      const signature = (req.headers["signature"] || req.headers["x-signature"]) as string | undefined;
      const isValid = verifyWebhookSignature(provider, req.body, signature);
      if (!isValid && process.env.NODE_ENV === "production") {
        res.status(401).json({ error: "Invalid webhook signature" });
        return;
      }

      const rawStatus = (req.body.status || "COMPLETED").toString().toUpperCase();
      isCompleted =
        rawStatus === "SUCCESS" ||
        rawStatus === "COMPLETED" ||
        rawStatus === "PAID" ||
        rawStatus === "200";
    }

    if (!reference) {
      throw new BadRequestError(
        "Transaction reference not found in webhook body",
      );
    }

    const isShop = reference.startsWith("ETK-SHOP");
    const result = isShop
      ? await shopService.processShopPaymentWebhook(provider, {
          reference,
          status: isCompleted ? "COMPLETED" : "FAILED",
          providerTxnId: providerTxnId || reference,
          rawPayload: req.body,
        })
      : await subscriptionService.processPaymentWebhook(provider, {
          reference,
          status: isCompleted ? "COMPLETED" : "FAILED",
          providerTxnId: providerTxnId || reference,
          rawPayload: req.body,
        });

    res
      .status(200)
      .json(formatSuccessResponse(result, "Webhook processed successfully"));
  } catch (error) {
    next(error);
  }
}



export async function verifyPayment(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const { reference } = req.params;
    const transaction = await prisma.paymentTransaction.findUnique({
      where: { reference },
      include: { parent: true },
    });

    if (!transaction) {
      throw new NotFoundError(`Transaction reference ${reference} not found`);
    }

    if (transaction.status === PaymentStatus.COMPLETED) {
      res.json(formatSuccessResponse({
        status: "COMPLETED",
        reference: transaction.reference,
        alreadyProcessed: true,
      }, "Payment is already completed and active"));
      return;
    }

    /* Legacy Chapa & Stripe verifyPayment branches commented out
    let isVerified = false;
    if (transaction.provider === PaymentProvider.CHAPA) {
      isVerified = await verifyChapaTransaction(reference);
    } else if (transaction.provider === PaymentProvider.STRIPE) {
      isVerified = await verifyStripeTransaction(reference, transaction.providerTxnId || undefined);
    }
    */
    const isVerified = false;

    if (isVerified) {
      const isShop = reference.startsWith("ETK-SHOP");
      const result = isShop
        ? await shopService.processShopPaymentWebhook(transaction.provider, {
            reference,
            status: "COMPLETED",
            providerTxnId: transaction.providerTxnId || reference,
          })
        : await subscriptionService.processPaymentWebhook(transaction.provider, {
            reference,
            status: "COMPLETED",
            providerTxnId: transaction.providerTxnId || reference,
          });

      res.json(formatSuccessResponse(result, "Payment successfully verified with gateway"));
      return;
    }

    res.json(formatSuccessResponse({
      status: transaction.status,
      reference: transaction.reference,
      verified: false,
    }, "Payment is still pending"));
  } catch (err) {
    next(err);
  }
}

/**
 * Real payment success return page (branded for Ethio Kids).
 */
export async function renderPaymentSuccessPage(
  req: Request,
  res: Response,
): Promise<void> {
  const ref = (req.query.ref as string) || "";
  const provider = (req.query.provider as string) || "CHAPA";

  /* Legacy Chapa & Stripe return auto-verification commented out
  if (ref) {
    try {
      if (provider === "CHAPA") {
        const isVerified = await verifyChapaTransaction(ref);
        if (isVerified) {
          await subscriptionService.processPaymentWebhook(PaymentProvider.CHAPA, {
            reference: ref,
            status: "COMPLETED",
          });
        }
      } else if (provider === "STRIPE") {
        const isVerified = await verifyStripeTransaction(ref);
        if (isVerified) {
          await subscriptionService.processPaymentWebhook(PaymentProvider.STRIPE, {
            reference: ref,
            status: "COMPLETED",
          });
        }
      }
    } catch (e: any) {
      logger.warn(`Auto-verification on return failed: ${e.message}`);
    }
  }
  */
  void provider;

  const html = `
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta http-equiv="refresh" content="2;url=/login">
  <title>Payment Successful - Ethio Kids</title>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; background: #F3F7EE; margin: 0; padding: 24px; display: flex; justify-content: center; align-items: center; min-height: 90vh; }
    .card { background: white; border-radius: 28px; box-shadow: 0 10px 30px rgba(0,0,0,0.06); max-width: 420px; width: 100%; padding: 36px 28px; text-align: center; border: 1px solid #E0EAD7; }
    .icon-badge { width: 72px; height: 72px; background: #E7F6D4; color: #75B821; border-radius: 50%; display: flex; align-items: center; justify-content: center; margin: 0 auto 20px; font-size: 38px; }
    h2 { margin: 0 0 10px 0; color: #191D17; font-size: 24px; font-weight: 800; }
    p { margin: 0 0 20px 0; color: #798473; font-size: 14px; line-height: 1.5; }
    .ref-box { background: #EEF5E7; border-radius: 12px; padding: 10px 14px; font-family: monospace; font-size: 13px; color: #191D17; margin-bottom: 24px; word-break: break-all; }
    .btn { display: block; width: 100%; box-sizing: border-box; padding: 16px; border-radius: 20px; text-decoration: none; font-size: 16px; font-weight: 800; background: #9BE137; color: #191D17; box-shadow: 0 4px 14px rgba(155,225,55,0.4); margin-bottom: 12px; }
  </style>
  <script>
    setTimeout(function() {
      try {
        window.location.href = "ethio-kids://login";
      } catch (e) {}
      setTimeout(function() {
        window.location.href = "/login";
      }, 400);
    }, 1500);
  </script>
</head>
<body>
  <div class="card">
    <div class="icon-badge">✓</div>
    <h2>ክፍያዎ ተጠናቋል!</h2>
    <p>የኢትዮ ኪድስ የቤተሰብ ምዝገባዎ ነቅቷል። አሁን ወደ መግቢያ ገጽ እየተላለፉ ነው...</p>
    ${ref ? `<div class="ref-box">Ref: ${ref}</div>` : ""}
    <a href="/login" class="btn" onclick="window.location.href='ethio-kids://login'; setTimeout(function(){ window.location.href='/login'; }, 200); return false;">ወደ መግቢያ ገጽ ይሂዱ (Login)</a>
    <p style="font-size: 12px; color: #94A3B8;">ራስ-ሰር ካልተዛወረ ከላይ ያለውን አዝራር ይጫኑ</p>
  </div>
</body>
</html>
  `;
  res.setHeader("Content-Type", "text/html");
  res.send(html);
}

/**
 * Real payment cancel page.
 */
export async function renderPaymentCancelPage(
  req: Request,
  res: Response,
): Promise<void> {
  const ref = (req.query.ref as string) || "";
  const html = `
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Payment Cancelled</title>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; background: #f8fafc; padding: 24px; text-align: center; }
    .card { background: white; max-width: 400px; margin: 40px auto; padding: 32px; border-radius: 24px; box-shadow: 0 10px 25px rgba(0,0,0,0.06); }
    h2 { color: #dc2626; font-size: 22px; }
    p { color: #64748b; font-size: 14px; }
  </style>
</head>
<body>
  <div class="card">
    <h2>ክፍያው ተሰርዟል</h2>
    <p>ክፍያው አልተጠናቀቀም። ወደ ኢትዮ ኪድስ መተግበሪያ ተመልሰው እንደገና መሞከር ይችላሉ።</p>
    ${ref ? `<p style="font-size: 11px; color: #94a3b8;">Ref: ${ref}</p>` : ""}
  </div>
</body>
</html>
  `;
  res.setHeader("Content-Type", "text/html");
  res.send(html);
}
