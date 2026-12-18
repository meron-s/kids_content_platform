import { prisma } from "../../config/database";
import { BadRequestError, NotFoundError } from "../../errors/app-error";
import { CreatorStatus, LedgerEntryType, PayoutMethod, Prisma, WithdrawalStatus } from "@prisma/client";
import { notifyUser } from "../notification/notification.service";

export interface MonetizationSettingsDto {
  id: string;
  minWatchHours: number;
  ratePerWatchHourEtb: number;
  ratePer1kViewsEtb: number;
  ratePerLikeEtb: number;
  bonusPerCompletedViewEtb: number;
  updatedBy: string | null;
  updatedAt: Date;
}

export interface CreatorMonetizationSummary {
  creatorId: string;
  userId: string;
  displayName: string;
  status: CreatorStatus;
  email: string | null;
  phone: string | null;
  paymentPref: string | null;
  paymentAccount: string | null;
  paymentPhone: string | null;
  paymentName: string | null;
  telebirrAccountName: string | null;
  cbeAccountName: string | null;
  totalVideos: number;
  publishedVideos: number;
  totalViews: number;
  completedViews: number;
  totalLikes: number;
  totalWatchSec: number;
  totalWatchMinutes: number;
  totalWatchHours: number;
  watchHoursAboveThreshold: number;
  // Paid vs unpaid tracking so admin never credits twice for the same watch hours/views
  paidWatchSec: number;
  paidWatchHours: number;
  paidViews: number;
  paidLikes: number;
  paidCompletedViews: number;
  unpaidWatchHours: number;
  unpaidViews: number;
  unpaidLikes: number;
  unpaidCompletedViews: number;
  // Eligibility
  minWatchHoursRequired: number;
  isKycVerified: boolean;
  meetsWatchHours: boolean;
  isMonetized: boolean;
  watchHoursProgressPercent: number;
  // Account balance & payout totals
  currentBalance: number;
  totalEarnedEtb: number;
  totalPaidEtb: number;
  pendingPayoutsEtb: number;
  payoutsCount: number;
  lastPaidAt: Date | null;
  recommendedBreakdown: {
    watchHoursAmountEtb: number;
    viewsAmountEtb: number;
    likesAmountEtb: number;
    completedBonusEtb: number;
    totalRecommendedEtb: number;
  };
}

/**
 * Fetches or seeds the singleton platform monetization & payout rate settings.
 */
export async function getMonetizationSettings(): Promise<MonetizationSettingsDto> {
  const settings = await prisma.monetizationSettings.upsert({
    where: { id: "default" },
    update: {},
    create: {
      id: "default",
      minWatchHours: 10.0,
      ratePerWatchHourEtb: new Prisma.Decimal("20.00"),
      ratePer1kViewsEtb: new Prisma.Decimal("10.00"),
      ratePerLikeEtb: new Prisma.Decimal("0.50"),
      bonusPerCompletedViewEtb: new Prisma.Decimal("0.10"),
    },
  });

  return {
    id: settings.id,
    minWatchHours: settings.minWatchHours,
    ratePerWatchHourEtb: Number(settings.ratePerWatchHourEtb),
    ratePer1kViewsEtb: Number(settings.ratePer1kViewsEtb),
    ratePerLikeEtb: Number(settings.ratePerLikeEtb),
    bonusPerCompletedViewEtb: Number(settings.bonusPerCompletedViewEtb),
    updatedBy: settings.updatedBy,
    updatedAt: settings.updatedAt,
  };
}

/**
 * Updates platform monetization threshold & multi-metric payout weights (Admin only).
 */
export async function updateMonetizationSettings(
  adminId: string,
  input: {
    minWatchHours?: number;
    ratePerWatchHourEtb?: number;
    ratePer1kViewsEtb?: number;
    ratePerLikeEtb?: number;
    bonusPerCompletedViewEtb?: number;
  },
): Promise<MonetizationSettingsDto> {
  await getMonetizationSettings();

  const updateData: Prisma.MonetizationSettingsUpdateInput = {
    updatedBy: adminId,
  };

  if (input.minWatchHours !== undefined) {
    if (input.minWatchHours < 0) throw new BadRequestError("Minimum watch hours cannot be negative");
    updateData.minWatchHours = Number(input.minWatchHours);
  }
  if (input.ratePerWatchHourEtb !== undefined) {
    if (input.ratePerWatchHourEtb < 0) throw new BadRequestError("Rate per watch hour cannot be negative");
    updateData.ratePerWatchHourEtb = new Prisma.Decimal(Number(input.ratePerWatchHourEtb).toFixed(2));
  }
  if (input.ratePer1kViewsEtb !== undefined) {
    if (input.ratePer1kViewsEtb < 0) throw new BadRequestError("Rate per 1k views cannot be negative");
    updateData.ratePer1kViewsEtb = new Prisma.Decimal(Number(input.ratePer1kViewsEtb).toFixed(2));
  }
  if (input.ratePerLikeEtb !== undefined) {
    if (input.ratePerLikeEtb < 0) throw new BadRequestError("Rate per like cannot be negative");
    updateData.ratePerLikeEtb = new Prisma.Decimal(Number(input.ratePerLikeEtb).toFixed(2));
  }
  if (input.bonusPerCompletedViewEtb !== undefined) {
    if (input.bonusPerCompletedViewEtb < 0) throw new BadRequestError("Completion bonus cannot be negative");
    updateData.bonusPerCompletedViewEtb = new Prisma.Decimal(Number(input.bonusPerCompletedViewEtb).toFixed(2));
  }

  const updated = await prisma.monetizationSettings.update({
    where: { id: "default" },
    data: updateData,
  });

  await prisma.auditLog.create({
    data: {
      adminId,
      action: "MONETIZATION_SETTINGS_UPDATED",
      targetType: "MonetizationSettings",
      targetId: "default",
      details: {
        minWatchHours: updated.minWatchHours,
        ratePerWatchHourEtb: Number(updated.ratePerWatchHourEtb),
        ratePer1kViewsEtb: Number(updated.ratePer1kViewsEtb),
        ratePerLikeEtb: Number(updated.ratePerLikeEtb),
        bonusPerCompletedViewEtb: Number(updated.bonusPerCompletedViewEtb),
      },
    },
  });

  return {
    id: updated.id,
    minWatchHours: updated.minWatchHours,
    ratePerWatchHourEtb: Number(updated.ratePerWatchHourEtb),
    ratePer1kViewsEtb: Number(updated.ratePer1kViewsEtb),
    ratePerLikeEtb: Number(updated.ratePerLikeEtb),
    bonusPerCompletedViewEtb: Number(updated.bonusPerCompletedViewEtb),
    updatedBy: updated.updatedBy,
    updatedAt: updated.updatedAt,
  };
}

/**
 * Calculates full monetization eligibility, watch metrics, and admin payout calculation for a creator.
 */
export async function getCreatorMonetizationSummary(
  creatorId: string,
  settingsArg?: MonetizationSettingsDto,
): Promise<CreatorMonetizationSummary> {
  const settings = settingsArg ?? (await getMonetizationSettings());

  const creator = await prisma.creatorProfile.findUnique({
    where: { id: creatorId },
    include: {
      user: { select: { email: true, phone: true } },
    },
  });
  if (!creator) {
    throw new NotFoundError("Creator profile not found");
  }

  const [
    totalVideos,
    publishedVideos,
    totalViews,
    completedViews,
    totalLikes,
    watchAgg,
    disbursedWithdrawals,
    pendingWithdrawals,
    creditEntries,
    latestLedger,
  ] = await Promise.all([
    prisma.video.count({ where: { creatorId } }),
    prisma.video.count({ where: { creatorId, status: "PUBLISHED" } }),
    prisma.watchHistory.count({ where: { video: { creatorId } } }),
    prisma.watchHistory.count({ where: { video: { creatorId }, completed: true } }),
    prisma.favorite.count({ where: { video: { creatorId } } }),
    prisma.watchHistory.aggregate({
      where: { video: { creatorId } },
      _sum: { totalWatchSec: true, progressSec: true },
    }),
    prisma.creatorWithdrawal.findMany({
      where: { creatorId, status: WithdrawalStatus.DISBURSED },
      orderBy: { disbursedAt: "desc" },
    }),
    prisma.creatorWithdrawal.findMany({
      where: { creatorId, status: { in: [WithdrawalStatus.PENDING, WithdrawalStatus.APPROVED] } },
    }),
    prisma.financialLedgerEntry.findMany({
      where: { creatorId, entryType: LedgerEntryType.CREDIT },
      orderBy: { createdAt: "desc" },
    }),
    prisma.financialLedgerEntry.findFirst({
      where: { creatorId },
      orderBy: { createdAt: "desc" },
    }),
  ]);

  const totalWatchSec = Math.max(
    watchAgg._sum.totalWatchSec || 0,
    watchAgg._sum.progressSec || 0,
  );
  const totalWatchMinutes = Math.round(totalWatchSec / 60);
  const totalWatchHours = Number((totalWatchSec / 3600).toFixed(2));

  // Derive previously settled metrics from ledger credit snapshots (monthly earnings credits) & legacy disbursements
  let paidWatchSec = 0;
  let paidViews = 0;
  let paidLikes = 0;
  let paidCompletedViews = 0;

  let totalEarnedEtb = 0;
  for (const entry of creditEntries) {
    totalEarnedEtb += Number(entry.amount);
    const snap = entry.metricsSnapshot as Record<string, any> | null;
    if (snap) {
      if (typeof snap.totalWatchSecAtPayout === "number") {
        paidWatchSec = Math.max(paidWatchSec, snap.totalWatchSecAtPayout);
      }
      if (typeof snap.totalViewsAtPayout === "number") {
        paidViews = Math.max(paidViews, snap.totalViewsAtPayout);
      }
      if (typeof snap.totalLikesAtPayout === "number") {
        paidLikes = Math.max(paidLikes, snap.totalLikesAtPayout);
      }
      if (typeof snap.completedViewsAtPayout === "number") {
        paidCompletedViews = Math.max(paidCompletedViews, snap.completedViewsAtPayout);
      }
    }
  }

  let totalPaidEtb = 0;
  for (const w of disbursedWithdrawals) {
    totalPaidEtb += Number(w.amount);
    const snap = w.metricsSnapshot as Record<string, any> | null;
    if (snap) {
      if (typeof snap.totalWatchSecAtPayout === "number") {
        paidWatchSec = Math.max(paidWatchSec, snap.totalWatchSecAtPayout);
      }
      if (typeof snap.totalViewsAtPayout === "number") {
        paidViews = Math.max(paidViews, snap.totalViewsAtPayout);
      }
      if (typeof snap.totalLikesAtPayout === "number") {
        paidLikes = Math.max(paidLikes, snap.totalLikesAtPayout);
      }
      if (typeof snap.completedViewsAtPayout === "number") {
        paidCompletedViews = Math.max(paidCompletedViews, snap.completedViewsAtPayout);
      }
    }
  }

  const currentBalance = Math.max(0, latestLedger ? Number(latestLedger.balanceAfter) : 0);
  const pendingPayoutsEtb = pendingWithdrawals.reduce((sum, w) => sum + Number(w.amount), 0);

  const minReq = settings.minWatchHours;
  const thresholdSec = Math.round(minReq * 3600);
  const isKycVerified = creator.status === CreatorStatus.APPROVED;
  const meetsWatchHours = minReq <= 0 || totalWatchHours >= minReq;
  const isMonetized = isKycVerified && meetsWatchHours;
  const watchHoursProgressPercent =
    minReq <= 0
      ? 100
      : Math.min(100, Math.round((totalWatchHours / minReq) * 100));

  // Threshold watch hours earn 0; counting starts from 0 only above the threshold!
  const watchHoursAboveThreshold = Math.max(0, Number((totalWatchHours - minReq).toFixed(2)));
  const effectiveWatchBaselineSec = Math.max(paidWatchSec, thresholdSec);

  const paidWatchHours = Number((paidWatchSec / 3600).toFixed(2));
  const unpaidWatchSec = isMonetized ? Math.max(0, totalWatchSec - effectiveWatchBaselineSec) : 0;
  const unpaidWatchHours = Number((unpaidWatchSec / 3600).toFixed(2));
  const unpaidViews = isMonetized ? Math.max(0, totalViews - paidViews) : 0;
  const unpaidLikes = isMonetized ? Math.max(0, totalLikes - paidLikes) : 0;
  const unpaidCompletedViews = isMonetized ? Math.max(0, completedViews - paidCompletedViews) : 0;

  // Admin monthly video metric calculation (strictly for hours above threshold & unsettled engagement when monetized)
  const watchHoursAmountEtb = isMonetized
    ? Number((unpaidWatchHours * settings.ratePerWatchHourEtb).toFixed(2))
    : 0;
  const viewsAmountEtb = isMonetized
    ? Number(((unpaidViews / 1000) * settings.ratePer1kViewsEtb).toFixed(2))
    : 0;
  const likesAmountEtb = isMonetized
    ? Number((unpaidLikes * settings.ratePerLikeEtb).toFixed(2))
    : 0;
  const completedBonusEtb = isMonetized
    ? Number((unpaidCompletedViews * settings.bonusPerCompletedViewEtb).toFixed(2))
    : 0;
  const totalRecommendedEtb = Number(
    (watchHoursAmountEtb + viewsAmountEtb + likesAmountEtb + completedBonusEtb).toFixed(2),
  );

  return {
    creatorId: creator.id,
    userId: creator.userId,
    displayName: creator.displayName,
    status: creator.status,
    email: creator.user?.email ?? null,
    phone: creator.user?.phone ?? null,
    paymentPref: creator.paymentPref,
    paymentAccount: creator.paymentAccount,
    paymentPhone: creator.paymentPhone,
    paymentName: creator.paymentName,
    telebirrAccountName: creator.telebirrAccountName,
    cbeAccountName: creator.cbeAccountName,
    totalVideos,
    publishedVideos,
    totalViews,
    completedViews,
    totalLikes,
    totalWatchSec,
    totalWatchMinutes,
    totalWatchHours,
    watchHoursAboveThreshold,
    paidWatchSec,
    paidWatchHours,
    paidViews,
    paidLikes,
    paidCompletedViews,
    unpaidWatchHours,
    unpaidViews,
    unpaidLikes,
    unpaidCompletedViews,
    minWatchHoursRequired: minReq,
    isKycVerified,
    meetsWatchHours,
    isMonetized,
    watchHoursProgressPercent,
    currentBalance: Number(currentBalance.toFixed(2)),
    totalEarnedEtb: Number(totalEarnedEtb.toFixed(2)),
    totalPaidEtb: Number(totalPaidEtb.toFixed(2)),
    pendingPayoutsEtb: Number(pendingPayoutsEtb.toFixed(2)),
    payoutsCount: disbursedWithdrawals.length,
    lastPaidAt: disbursedWithdrawals[0]?.disbursedAt ?? null,
    recommendedBreakdown: {
      watchHoursAmountEtb,
      viewsAmountEtb,
      likesAmountEtb,
      completedBonusEtb,
      totalRecommendedEtb,
    },
  };
}

/**
 * Lists all creators with their full monetization eligibility & multi-metric calculation for Admin Portal.
 */
export async function listCreatorsMonetizationReport() {
  const settings = await getMonetizationSettings();
  const creators = await prisma.creatorProfile.findMany({
    orderBy: { createdAt: "desc" },
    select: { id: true },
  });

  const summaries = await Promise.all(
    creators.map((c) => getCreatorMonetizationSummary(c.id, settings)),
  );

  return {
    settings,
    creators: summaries,
  };
}

/**
 * Admin monthly/periodic video earnings credit: settles unpaid watch hours (counted above threshold) & engagement metrics
 * strictly from Admin-configured rates into the creator's Account Balance (CREDIT ledger entry).
 */
export async function adminCreditCreatorEarnings(
  adminId: string,
  input: {
    creatorId: string;
    notes?: string;
  },
) {
  const settings = await getMonetizationSettings();
  const summary = await getCreatorMonetizationSummary(input.creatorId, settings);

  if (!summary.isKycVerified) {
    throw new BadRequestError("Creator must be KYC verified before crediting earnings");
  }
  if (!summary.meetsWatchHours) {
    throw new BadRequestError(
      `Creator has not reached minimum ${summary.minWatchHoursRequired} watch hours threshold`,
    );
  }

  const amountNum = Number(summary.recommendedBreakdown.totalRecommendedEtb.toFixed(2));
  if (amountNum <= 0) {
    throw new BadRequestError(
      "No uncredited earnings available from current video metrics above the threshold",
    );
  }

  const metricsSnapshot = {
    totalWatchSecAtPayout: summary.totalWatchSec,
    totalWatchHoursAtPayout: summary.totalWatchHours,
    watchHoursAboveThreshold: summary.watchHoursAboveThreshold,
    unpaidWatchHoursSettled: summary.unpaidWatchHours,
    totalViewsAtPayout: summary.totalViews,
    unpaidViewsSettled: summary.unpaidViews,
    totalLikesAtPayout: summary.totalLikes,
    unpaidLikesSettled: summary.unpaidLikes,
    completedViewsAtPayout: summary.completedViews,
    unpaidCompletedViewsSettled: summary.unpaidCompletedViews,
    minWatchHoursRequired: settings.minWatchHours,
    ratesUsed: {
      ratePerWatchHourEtb: settings.ratePerWatchHourEtb,
      ratePer1kViewsEtb: settings.ratePer1kViewsEtb,
      ratePerLikeEtb: settings.ratePerLikeEtb,
      bonusPerCompletedViewEtb: settings.bonusPerCompletedViewEtb,
    },
    recommendedAmountEtb: amountNum,
    creditedAmountEtb: amountNum,
  };

  const ledgerEntry = await prisma.$transaction(async (tx) => {
    const latestLedger = await tx.financialLedgerEntry.findFirst({
      where: { creatorId: summary.creatorId },
      orderBy: { createdAt: "desc" },
    });
    const prevBalance = latestLedger ? Number(latestLedger.balanceAfter) : 0;
    const balanceAfter = Number((prevBalance + amountNum).toFixed(2));

    const entry = await tx.financialLedgerEntry.create({
      data: {
        creatorId: summary.creatorId,
        entryType: LedgerEntryType.CREDIT,
        amount: new Prisma.Decimal(amountNum.toFixed(2)),
        currency: "ETB",
        reason:
          input.notes?.trim() ||
          `Monthly Video Earnings (${summary.unpaidWatchHours.toFixed(2)}h above ${settings.minWatchHours}h threshold, ${summary.unpaidViews} views)`,
        metricsSnapshot,
        balanceAfter: new Prisma.Decimal(balanceAfter.toFixed(2)),
      },
    });

    await tx.auditLog.create({
      data: {
        adminId,
        action: "ADMIN_CREDIT_CREATOR_EARNINGS",
        targetType: "FinancialLedgerEntry",
        targetId: entry.id,
        details: {
          creatorId: summary.creatorId,
          creatorName: summary.displayName,
          amountEtb: amountNum,
          newBalanceEtb: balanceAfter,
          metricsSnapshot,
        },
      },
    });

    return entry;
  });

  await notifyUser(summary.userId, {
    title: "Video Earnings Credited!",
    message: `Ethio Kids Admin credited ETB ${amountNum.toFixed(2)} to your account balance based on your video performance (${summary.unpaidWatchHours.toFixed(2)}h above threshold). You can now request a payout.`,
    type: "EARNINGS_CREDITED",
    entityType: "FinancialLedgerEntry",
    entityId: ledgerEntry.id,
  });

  return {
    ...ledgerEntry,
    amount: Number(ledgerEntry.amount),
    balanceAfter: Number(ledgerEntry.balanceAfter),
  };
}

/**
 * Direct unrequested payouts are disabled so money only leaves on a creator-submitted payout request.
 */
export async function adminPayCreator(
  _adminId: string,
  _input: {
    creatorId: string;
    amount: number;
    paymentMethod?: PayoutMethod;
    paymentAccount?: string;
    accountName?: string;
    transactionRef?: string;
    notes?: string;
  },
) {
  throw new BadRequestError(
    "Direct unrequested payouts are disabled. Credit metric-calculated earnings to the creator's balance first, and transfer payouts only when requested by the creator.",
  );
}
