import { randomUUID } from "crypto";
import { prisma } from "../../config/database";
import { env } from "../../config/env";
import * as storageService from "../../services/storage.service";
import { logger } from "../../utils/logger";
import { logAdminAction } from "../admin/audit.service";

export interface InternationalPaymentAccount {
  id: string;
  name: string;
  accountNumber: string;
  accountName: string;
  instructions: string;
  logoUrl: string;
}

export interface PaymentAccountsConfig {
  telebirrAccount: string;
  telebirrAccountName: string;
  telebirrLogoUrl: string;
  cbeAccount: string;
  cbeAccountName: string;
  cbeLogoUrl: string;
  internationalAccounts: InternationalPaymentAccount[];
  updatedAt?: Date;
}

const DEFAULT_ID = "default";

function resolveLogoUrl(raw?: string | null): string {
  const val = (raw || "").trim();
  if (!val) return "";
  if (val.startsWith("data:image/") || val.startsWith("http://") || val.startsWith("https://")) {
    return val;
  }
  const baseUrl = env.APP_BASE_URL.replace(/\/$/, "");
  if (val.startsWith("/")) return `${baseUrl}${val}`;
  return `${baseUrl}/ethio-kids-media/${val}`;
}

async function persistLogoInput(
  keyPrefix: string,
  rawLogo?: string | null,
): Promise<string | undefined> {
  if (rawLogo === undefined) return undefined;
  const trimmed = (rawLogo || "").trim();
  if (!trimmed) return "";

  if (
    trimmed.startsWith("http://") ||
    trimmed.startsWith("https://") ||
    trimmed.startsWith("/")
  ) {
    return trimmed;
  }

  let mimeType = "image/png";
  let cleanBase64 = trimmed;
  const headerMatch = /^data:(image\/[a-zA-Z0-9.+-]+);base64,(.+)$/s.exec(trimmed);
  if (headerMatch) {
    mimeType = headerMatch[1].toLowerCase();
    cleanBase64 = headerMatch[2].trim();
  } else if (trimmed.startsWith("/9j/")) {
    mimeType = "image/jpeg";
  } else if (trimmed.startsWith("UklGR")) {
    mimeType = "image/webp";
  }

  const ext = mimeType.includes("png")
    ? "png"
    : mimeType.includes("webp")
      ? "webp"
      : "jpg";
  const storageKey = `payment-logos/${keyPrefix}-${Date.now()}.${ext}`;

  try {
    const buffer = Buffer.from(cleanBase64, "base64");
    if (buffer.length > 0) {
      await storageService.uploadBuffer(storageKey, buffer, mimeType);
      const baseUrl = env.APP_BASE_URL.replace(/\/$/, "");
      return `${baseUrl}/ethio-kids-media/${storageKey}`;
    }
  } catch (err: any) {
    logger.warn(
      `[PaymentAccounts] Logo object storage upload failed (${err?.message || err}); storing inline fallback.`,
    );
  }

  return `data:${mimeType};base64,${cleanBase64}`;
}

function normalizeInternationalAccounts(raw: unknown): InternationalPaymentAccount[] {
  if (!Array.isArray(raw)) return [];
  const results: InternationalPaymentAccount[] = [];
  for (const item of raw) {
    if (!item || typeof item !== "object") continue;
    const obj = item as Record<string, any>;
    const name = String(obj.name || "").trim();
    const accountNumber = String(obj.accountNumber || "").trim();
    if (!name || !accountNumber) continue;
    results.push({
      id: String(obj.id || randomUUID()).trim(),
      name,
      accountNumber,
      accountName: String(obj.accountName || "").trim(),
      instructions: String(obj.instructions || "").trim(),
      logoUrl: resolveLogoUrl(obj.logoUrl),
    });
  }
  return results;
}

export async function getPaymentSettings(): Promise<PaymentAccountsConfig> {
  const row = await prisma.paymentSettings.findUnique({
    where: { id: DEFAULT_ID },
  });

  return {
    telebirrAccount: row?.telebirrAccount ?? "",
    telebirrAccountName: row?.telebirrAccountName ?? "",
    telebirrLogoUrl: resolveLogoUrl(row?.telebirrLogoUrl),
    cbeAccount: row?.cbeAccount ?? "",
    cbeAccountName: row?.cbeAccountName ?? "",
    cbeLogoUrl: resolveLogoUrl(row?.cbeLogoUrl),
    internationalAccounts: normalizeInternationalAccounts(row?.internationalAccounts),
    updatedAt: row?.updatedAt,
  };
}

export async function updatePaymentSettings(
  data: {
    telebirrAccount?: string;
    telebirrAccountName?: string;
    telebirrLogoUrl?: string;
    cbeAccount?: string;
    cbeAccountName?: string;
    cbeLogoUrl?: string;
    internationalAccounts?: Array<{
      id?: string;
      name: string;
      accountNumber: string;
      accountName?: string;
      instructions?: string;
      logoUrl?: string;
    }>;
  },
  adminId?: string,
  ipAddress?: string,
): Promise<PaymentAccountsConfig> {
  const [resolvedTelebirrLogo, resolvedCbeLogo] = await Promise.all([
    persistLogoInput("telebirr", data.telebirrLogoUrl),
    persistLogoInput("cbe", data.cbeLogoUrl),
  ]);

  let normalizedIntl: InternationalPaymentAccount[] | undefined;
  if (data.internationalAccounts !== undefined) {
    normalizedIntl = [];
    for (const item of data.internationalAccounts) {
      const name = String(item?.name || "").trim();
      const accountNumber = String(item?.accountNumber || "").trim();
      if (!name || !accountNumber) continue;
      const id = String(item?.id || randomUUID()).trim();
      const persistedLogo = await persistLogoInput(`intl-${id}`, item?.logoUrl ?? "");
      normalizedIntl.push({
        id,
        name,
        accountNumber,
        accountName: String(item?.accountName || "").trim(),
        instructions: String(item?.instructions || "").trim(),
        logoUrl: persistedLogo ?? "",
      });
    }
  }

  const clean = {
    ...(data.telebirrAccount !== undefined && {
      telebirrAccount: data.telebirrAccount.trim(),
    }),
    ...(data.telebirrAccountName !== undefined && {
      telebirrAccountName: data.telebirrAccountName.trim(),
    }),
    ...(resolvedTelebirrLogo !== undefined && {
      telebirrLogoUrl: resolvedTelebirrLogo,
    }),
    ...(data.cbeAccount !== undefined && {
      cbeAccount: data.cbeAccount.trim(),
    }),
    ...(data.cbeAccountName !== undefined && {
      cbeAccountName: data.cbeAccountName.trim(),
    }),
    ...(resolvedCbeLogo !== undefined && {
      cbeLogoUrl: resolvedCbeLogo,
    }),
    ...(normalizedIntl !== undefined && {
      internationalAccounts: normalizedIntl as any,
    }),
    ...(adminId ? { updatedBy: adminId } : {}),
  };

  const updated = await prisma.paymentSettings.upsert({
    where: { id: DEFAULT_ID },
    update: clean,
    create: {
      id: DEFAULT_ID,
      telebirrAccount: data.telebirrAccount?.trim() ?? "",
      telebirrAccountName: data.telebirrAccountName?.trim() ?? "",
      telebirrLogoUrl: resolvedTelebirrLogo ?? "",
      cbeAccount: data.cbeAccount?.trim() ?? "",
      cbeAccountName: data.cbeAccountName?.trim() ?? "",
      cbeLogoUrl: resolvedCbeLogo ?? "",
      internationalAccounts: (normalizedIntl ?? []) as any,
      updatedBy: adminId || null,
    },
  });

  if (adminId) {
    await logAdminAction({
      adminId,
      action: "PAYMENT_ACCOUNTS_UPDATED",
      targetType: "PaymentSettings",
      targetId: DEFAULT_ID,
      details: {
        hasTelebirr: Boolean(updated.telebirrAccount),
        hasCbe: Boolean(updated.cbeAccount),
        internationalCount: normalizeInternationalAccounts(updated.internationalAccounts).length,
      },
      ipAddress,
    });
  }

  return {
    telebirrAccount: updated.telebirrAccount,
    telebirrAccountName: updated.telebirrAccountName,
    telebirrLogoUrl: resolveLogoUrl(updated.telebirrLogoUrl),
    cbeAccount: updated.cbeAccount,
    cbeAccountName: updated.cbeAccountName,
    cbeLogoUrl: resolveLogoUrl(updated.cbeLogoUrl),
    internationalAccounts: normalizeInternationalAccounts(updated.internationalAccounts),
    updatedAt: updated.updatedAt,
  };
}
