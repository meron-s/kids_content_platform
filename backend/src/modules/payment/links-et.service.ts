import { PaymentProvider } from "@prisma/client";
import { randomUUID } from "node:crypto";
import { env } from "../../config/env";
import {
  AppError,
  BadRequestError,
  TooManyRequestsError,
} from "../../errors/app-error";
import { logger } from "../../utils/logger";

export interface VerifyReceiptImageInput {
  imageBase64: string;
  provider: PaymentProvider;
  expectedAccount?: string;
  expectedName?: string;
  expectedAmount: number;
  fetchImpl?: typeof fetch;
}

export interface VerifiedReceiptResult {
  verified: boolean;
  receiptSource: string;
  providerRef: string | null;
  paidAmount: number;
  checkedBefore: boolean;
}

// links.et measures the base64 value itself, not the decoded image bytes.
const MAX_BASE64_BYTES = 5 * 1024 * 1024;

const ALLOWED_SOURCES_BY_PROVIDER: Record<string, string[]> = {
  [PaymentProvider.TELEBIRR]: ["telebirr-html"],
  [PaymentProvider.CBE_BIRR]: ["cbe-pdf", "mb-json", "cbebirr-pdf"],
};

function stripDataUrlPrefix(raw: string): string {
  const trimmed = raw.trim();
  const commaIdx = trimmed.indexOf(",");
  if (trimmed.startsWith("data:") && commaIdx !== -1) {
    return trimmed.slice(commaIdx + 1).trim();
  }
  return trimmed;
}

function extractSafeReceiptReference(
  payload: any,
  receipt: Record<string, any>,
): string | null {
  const candidates = [
    payload?.detector?.reference,
    receipt?.reference,
    receipt?.transactionNumber,
    receipt?.receiptNo,
    receipt?.txRef,
    receipt?.ftReference,
    receipt?.invoiceNo,
    receipt?.id,
  ];

  for (const candidate of candidates) {
    if (typeof candidate === "string" && candidate.trim().length > 0) {
      const cleaned = candidate.trim();
      // Never persist or expose a full bank receipt URL as a reference
      if (!cleaned.startsWith("http://") && !cleaned.startsWith("https://")) {
        return cleaned;
      }
    }
  }
  return null;
}

function mapLinksEtHttpError(status: number, body: any): Error {
  const errObj = typeof body?.error === "object" && body?.error ? body.error : null;
  const code = (errObj?.code as string | undefined) || "";
  const message =
    (errObj?.message as string | undefined) ||
    (typeof body?.error === "string" ? body.error : "") ||
    "Receipt verification failed";

  if (status === 401 || code === "missing_key" || code === "invalid_key" || code === "revoked_key") {
    logger.error(`[Links.et] Authentication failure (${code || status})`);
    return new AppError(
      "Receipt verification service is not configured properly on the server.",
      503,
    );
  }

  if (status === 429) {
    if (
      code === "quota_exceeded" ||
      code === "image_cap_reached" ||
      code === "ocr_daily_cap_reached"
    ) {
      logger.error(`[Links.et] Verification quota reached (${code})`);
      return new TooManyRequestsError(
        "Verification service quota reached. Please try again later or contact support.",
      );
    }
    return new TooManyRequestsError(
      "Too many verification requests right now. Please wait a moment and try again.",
    );
  }

  if (code === "not_an_image") {
    return new BadRequestError("Please upload a valid payment receipt image (PNG or JPEG).");
  }
  if (code === "image_too_large") {
    return new BadRequestError("Receipt image is too large. Please upload an image under 5 MB.");
  }
  if (code === "detection_failed") {
    return new BadRequestError(
      "Could not clearly read a Telebirr or CBE receipt from this photo. Please upload a clear screenshot.",
    );
  }
  if (status === 503 || code === "ai_not_configured") {
    return new AppError(
      "Receipt verification service is temporarily unavailable.",
      503,
    );
  }
  if (status === 502) {
    return new BadRequestError(
      "Could not reach the bank to confirm this receipt right now. Please try again in a minute.",
    );
  }

  // Strip any URL if links.et included one in upstream failure message
  const sanitizedMsg = message.replace(/https?:\/\/\S+/gi, "[receipt]");
  return new BadRequestError(sanitizedMsg || "Could not verify payment receipt");
}

async function pollVerificationIfQueued(
  baseUrl: string,
  apiKey: string,
  statusUrl: string,
  fetchFn: typeof fetch,
): Promise<any> {
  const targetUrl = statusUrl.startsWith("http")
    ? statusUrl
    : `${baseUrl}${statusUrl.startsWith("/") ? "" : "/"}${statusUrl}`;

  // A queued request can be waiting for a bank egress slot. Keep the request
  // alive for the documented upstream ceiling instead of failing after 12s.
  for (let attempt = 0; attempt < 120; attempt++) {
    await new Promise((r) => setTimeout(r, 1000));
    const pollRes = await fetchFn(targetUrl, {
      method: "GET",
      headers: { "x-api-key": apiKey },
    });
    const pollBody: any = await pollRes.json().catch(() => ({}));
    if (pollRes.status === 202 || pollBody?.processingStatus === "queued" || pollBody?.processingStatus === "processing") {
      continue;
    }
    if (!pollRes.ok) {
      throw mapLinksEtHttpError(pollRes.status, pollBody);
    }
    return pollBody;
  }

  throw new BadRequestError(
    "Bank receipt verification timed out. Please try again in a minute.",
  );
}

/**
 * Verifies a Telebirr or CBE receipt screenshot via links.et /api/verify-image.
 * Enforces receiver account/name, expected Birr amount, source type, and duplicate checks.
 */
export async function verifyReceiptImageWithLinksEt(
  input: VerifyReceiptImageInput,
): Promise<VerifiedReceiptResult> {
  const apiKey = (env.LINKS_ET_API_KEY || process.env.LINKS_ET_API_KEY || "").trim();
  if (!apiKey) {
    throw new AppError(
      "Payment verification service key (LINKS_ET_API_KEY) is not configured on the server.",
      503,
    );
  }

  const cleanBase64 = stripDataUrlPrefix(input.imageBase64);
  if (!cleanBase64) {
    throw new BadRequestError("Payment screenshot image is required.");
  }
  if (Buffer.byteLength(cleanBase64, "utf8") > MAX_BASE64_BYTES) {
    throw new BadRequestError("Receipt image must be under 5 MB.");
  }

  const baseUrl = (env.LINKS_ET_BASE_URL || "https://links.et").replace(/\/$/, "");
  const fetchFn = input.fetchImpl || fetch;

  const expectPayload: Record<string, any> = {
    amount: input.expectedAmount,
  };
  if (input.expectedAccount && input.expectedAccount.trim().length > 0) {
    expectPayload.receiverAccount = input.expectedAccount.trim();
  }
  if (input.expectedName && input.expectedName.trim().length > 0) {
    expectPayload.receiverName = input.expectedName.trim();
  }

  const response = await fetchFn(`${baseUrl}/api/verify-image`, {
    method: "POST",
    headers: {
      "x-api-key": apiKey,
      "content-type": "application/json",
      // A unique key prevents an infrastructure retry from starting a second
      // bank lookup for the same upload.
      "Idempotency-Key": randomUUID(),
    },
    body: JSON.stringify({
      images: [{ imageBase64: cleanBase64 }],
      expect: expectPayload,
    }),
  });

  let payload: any = await response.json().catch(() => ({}));

  if (response.status === 202 && payload?.statusUrl) {
    payload = await pollVerificationIfQueued(
      baseUrl,
      apiKey,
      payload.statusUrl,
      fetchFn,
    );
  } else if (!response.ok) {
    throw mapLinksEtHttpError(response.status, payload);
  }

  // Always read the bank-verified receipt from upstream.result.receipt (not detector output)
  const upstreamResult = payload?.upstream?.result ?? payload;
  if (payload?.ok === false || upstreamResult?.ok !== true || !upstreamResult?.receipt) {
    throw mapLinksEtHttpError(response.status === 200 ? 400 : response.status, {
      error: upstreamResult?.error || payload?.error || "Bank did not confirm this receipt.",
    });
  }

  const receipt = upstreamResult.receipt as Record<string, any>;
  const receiptSource = String(receipt.source || "").trim();

  // Switch strictly on receipt.source (never on host or providerKey)
  const allowedSources = ALLOWED_SOURCES_BY_PROVIDER[input.provider] || [];
  if (!allowedSources.includes(receiptSource)) {
    throw new BadRequestError(
      input.provider === PaymentProvider.TELEBIRR
        ? "Uploaded receipt does not match Telebirr. Please upload your Telebirr receipt screenshot."
        : "Uploaded receipt does not match CBE. Please upload your CBE transfer receipt screenshot.",
    );
  }

  // Enforce receiver match so a receipt paid to another account cannot unlock the subscription
  const receiverCheck = payload?.receiverCheck ?? upstreamResult?.receiverCheck;
  if (receiverCheck?.match === false) {
    throw new BadRequestError(
      "This payment was sent to a different account, not the configured Ethio Kids account.",
    );
  }
  if ((input.expectedAccount || input.expectedName) && receiverCheck?.match !== true) {
    throw new BadRequestError(
      "Could not confirm the Ethio Kids receiving account on this receipt. Please upload a clearer full receipt.",
    );
  }

  // Enforce paid Birr amount
  const amountCheck = payload?.amountCheck ?? upstreamResult?.amountCheck;
  if (
    !amountCheck ||
    amountCheck.result === "under" ||
    (amountCheck.match !== true && amountCheck.result !== "over")
  ) {
    const paidStr = amountCheck?.paid != null ? `${amountCheck.paid} ETB` : "an insufficient amount";
    throw new BadRequestError(
      `Receipt amount (${paidStr}) does not cover the required ${input.expectedAmount} ETB.`,
    );
  }

  const checkedBefore =
    upstreamResult?.history?.checkedBefore === true ||
    payload?.history?.checkedBefore === true;

  const providerRef = extractSafeReceiptReference(payload, receipt);

  return {
    verified: true,
    receiptSource,
    providerRef,
    paidAmount:
      typeof amountCheck?.paid === "number" ? amountCheck.paid : input.expectedAmount,
    checkedBefore,
  };
}
