import { prisma } from "../../config/database";
import { BadRequestError, NotFoundError, ForbiddenError } from "../../errors/app-error";
import { PayoutMethod, WithdrawalStatus, CreatorStatus, Prisma } from "@prisma/client";
import { debitCreator, creditCreator } from "./ledger.service";
import { getCreatorMonetizationSummary } from "./monetization.service";
import { notifyAdmins, notifyUser } from "../notification/notification.service";

export interface RequestPayoutInput {
  amount?: number;
  paymentMethod: string;
  paymentAccount: string;
  accountName?: string;
  notes?: string;
}

function normalizeCreatorPayoutMethod(rawMethod: string): PayoutMethod {
  const upper = (rawMethod || "").trim().toUpperCase();
  if (upper === "TELEBIRR") return PayoutMethod.TELEBIRR;
  if (upper === "CBE" || upper === "CBE_BIRR") return PayoutMethod.CBE_BIRR;
  throw new BadRequestError("Only Telebirr and CBE are supported for creator payouts");
}

function methodLabel(method: PayoutMethod): string {
  return method === PayoutMethod.CBE_BIRR ? "CBE" : "Telebirr";
}

export async function requestPayout(userId: string, data: RequestPayoutInput) {
  const creator = await prisma.creatorProfile.findUnique({
    where: { userId },
  });

  if (!creator) {
    throw new NotFoundError("Creator profile not found");
  }

  if (creator.status !== CreatorStatus.APPROVED) {
    throw new ForbiddenError(
      "Only verified creators can request payouts. Please complete identity KYC verification first.",
      { reason: "CREATOR_NOT_VERIFIED" }
    );
  }

  const monetization = await getCreatorMonetizationSummary(creator.id);
  if (!monetization.meetsWatchHours) {
    throw new ForbiddenError(
      `Minimum ${monetization.minWatchHoursRequired} watch hours required for monetization (current: ${monetization.totalWatchHours.toFixed(1)} hrs).`,
      { reason: "MIN_WATCH_HOURS_NOT_MET" }
    );
  }

  const latestLedger = await prisma.financialLedgerEntry.findFirst({
    where: { creatorId: creator.id },
    orderBy: { createdAt: "desc" },
  });
  const currentBalance = Math.max(0, latestLedger ? Number(latestLedger.balanceAfter) : 0);

  if (currentBalance <= 0) {
    throw new BadRequestError(
      "Your creator account balance is 0 ETB. Once your watch hours exceed the threshold and Admin credits your monthly video earnings, you can request a payout."
    );
  }

  const paymentMethod = normalizeCreatorPayoutMethod(data.paymentMethod);

  if (!data.paymentAccount || data.paymentAccount.trim().length === 0) {
    throw new BadRequestError("Payment account number or mobile phone is required");
  }

  const requestedAmount =
    typeof data.amount === "number" && !Number.isNaN(data.amount) && data.amount > 0
      ? Number(data.amount.toFixed(2))
      : Number(currentBalance.toFixed(2));

  if (requestedAmount <= 0) {
    throw new BadRequestError("Payout amount must be greater than 0 ETB");
  }
  if (requestedAmount > currentBalance) {
    throw new BadRequestError(
      `Requested payout (${requestedAmount.toFixed(2)} ETB) exceeds your available account balance (${currentBalance.toFixed(2)} ETB)`
    );
  }

  const metricsSnapshot = {
    availableBalanceBeforeRequest: currentBalance,
    requestedAmountEtb: requestedAmount,
    totalWatchHoursAtRequest: monetization.totalWatchHours,
    watchHoursAboveThreshold: monetization.watchHoursAboveThreshold,
    requestedAt: new Date().toISOString(),
  };

  const result = await prisma.$transaction(async (tx) => {
    const reason = `Payout Request via ${methodLabel(paymentMethod)} (${data.paymentAccount.trim()})`;
    const ledgerEntry = await debitCreator(creator.id, requestedAmount, reason);

    const withdrawal = await tx.creatorWithdrawal.create({
      data: {
        creatorId: creator.id,
        amount: new Prisma.Decimal(requestedAmount.toFixed(2)),
        currency: "ETB",
        paymentMethod,
        paymentAccount: data.paymentAccount.trim(),
        accountName:
          data.accountName?.trim() ||
          (paymentMethod === "CBE_BIRR"
            ? creator.cbeAccountName || creator.paymentName
            : creator.telebirrAccountName || creator.paymentName) ||
          creator.displayName,
        status: WithdrawalStatus.PENDING,
        notes:
          data.notes?.trim() ||
          `Payout request of ETB ${requestedAmount.toFixed(2)} to ${methodLabel(paymentMethod)} (${data.paymentAccount.trim()})`,
        metricsSnapshot,
      },
    });

    return {
      withdrawal: {
        ...withdrawal,
        amount: Number(withdrawal.amount),
      },
      ledgerEntry,
      message: "Payout request submitted and deducted from your account balance",
    };
  });

  await notifyAdmins({
    title: "New Creator Payout Request",
    message: `${creator.displayName} requested a payout of ETB ${requestedAmount.toFixed(2)} via ${methodLabel(paymentMethod)}.`,
    type: "PAYOUT_REQUEST",
    entityType: "CreatorWithdrawal",
    entityId: result.withdrawal.id,
  });

  return result;
}

export async function listCreatorPayouts(userId: string) {
  const creator = await prisma.creatorProfile.findUnique({
    where: { userId },
  });

  if (!creator) throw new NotFoundError("Creator profile not found");

  const withdrawals = await prisma.creatorWithdrawal.findMany({
    where: { creatorId: creator.id },
    orderBy: { createdAt: "desc" },
  });

  return withdrawals.map((w) => ({
    id: w.id,
    amount: Number(w.amount),
    currency: w.currency,
    paymentMethod: w.paymentMethod,
    paymentAccount: w.paymentAccount,
    accountName: w.accountName,
    status: w.status,
    rejectionReason: w.rejectionReason,
    transactionRef: w.transactionRef,
    notes: w.notes,
    metricsSnapshot: w.metricsSnapshot,
    disbursedAt: w.disbursedAt,
    createdAt: w.createdAt,
  }));
}

export async function listAllPayouts(query: {
  status?: string;
  page?: number;
  limit?: number;
}) {
  const safePage = Math.max(1, query.page || 1);
  const safeLimit = Math.min(100, Math.max(1, query.limit || 20));
  const skip = (safePage - 1) * safeLimit;

  const whereClause: any = {};
  if (query.status && query.status !== "ALL") {
    whereClause.status = query.status;
  }

  const [withdrawals, total] = await Promise.all([
    prisma.creatorWithdrawal.findMany({
      where: whereClause,
      include: {
        creator: {
          select: {
            id: true,
            displayName: true,
            avatarUrl: true,
            paymentPhone: true,
            paymentAccount: true,
          },
        },
      },
      orderBy: { createdAt: "desc" },
      skip,
      take: safeLimit,
    }),
    prisma.creatorWithdrawal.count({ where: whereClause }),
  ]);

  return {
    withdrawals: withdrawals.map((w) => ({
      id: w.id,
      creatorId: w.creatorId,
      creatorName: w.creator.displayName,
      amount: Number(w.amount),
      currency: w.currency,
      paymentMethod: w.paymentMethod,
      paymentAccount: w.paymentAccount,
      accountName: w.accountName,
      status: w.status,
      rejectionReason: w.rejectionReason,
      transactionRef: w.transactionRef,
      notes: w.notes,
      metricsSnapshot: w.metricsSnapshot,
      disbursedAt: w.disbursedAt,
      createdAt: w.createdAt,
    })),
    pagination: {
      page: safePage,
      limit: safeLimit,
      total,
      totalPages: Math.ceil(total / safeLimit),
    },
  };
}

export async function approvePayout(
  adminId: string,
  withdrawalId: string,
  options?: { amount?: number; notes?: string }
) {
  const withdrawal = await prisma.creatorWithdrawal.findUnique({
    where: { id: withdrawalId },
    include: {
      creator: { select: { userId: true, displayName: true } },
    },
  });

  if (!withdrawal) throw new NotFoundError("Withdrawal request not found");
  if (withdrawal.status !== WithdrawalStatus.PENDING) {
    throw new BadRequestError(`Cannot approve withdrawal with status: ${withdrawal.status}`);
  }

  const finalAmount = Number(withdrawal.amount);

  const updated = await prisma.creatorWithdrawal.update({
    where: { id: withdrawalId },
    data: {
      status: WithdrawalStatus.APPROVED,
      approvedBy: adminId,
      ...(options?.notes ? { notes: options.notes.trim() } : {}),
    },
  });

  await prisma.auditLog.create({
    data: {
      adminId,
      action: "PAYOUT_APPROVED",
      targetType: "CreatorWithdrawal",
      targetId: withdrawalId,
      details: {
        amount: finalAmount,
        paymentMethod: withdrawal.paymentMethod,
        approvedAt: new Date().toISOString(),
      },
    },
  });

  await notifyUser(withdrawal.creator.userId, {
    title: "Payout Request Approved",
    message:
      finalAmount > 0
        ? `Your ${methodLabel(withdrawal.paymentMethod)} payout request of ETB ${finalAmount.toFixed(2)} has been approved and is queued for disbursement.`
        : `Your ${methodLabel(withdrawal.paymentMethod)} payout request has been approved by Ethio Kids Admin.`,
    type: "PAYOUT_APPROVED",
    entityType: "CreatorWithdrawal",
    entityId: withdrawalId,
  });

  return {
    ...updated,
    amount: Number(updated.amount),
  };
}

export async function disbursePayout(
  adminId: string,
  withdrawalId: string,
  transactionRef?: string,
  options?: { amount?: number; notes?: string }
) {
  const withdrawal = await prisma.creatorWithdrawal.findUnique({
    where: { id: withdrawalId },
    include: {
      creator: { select: { id: true, userId: true, displayName: true } },
    },
  });

  if (!withdrawal) throw new NotFoundError("Withdrawal request not found");
  if (
    withdrawal.status !== WithdrawalStatus.PENDING &&
    withdrawal.status !== WithdrawalStatus.APPROVED
  ) {
    throw new BadRequestError(`Cannot disburse withdrawal with status: ${withdrawal.status}`);
  }

  const finalAmount = Number(withdrawal.amount);
  if (finalAmount <= 0) {
    throw new BadRequestError("Withdrawal request amount must be greater than 0 ETB to transfer");
  }

  const effectiveRef =
    transactionRef?.trim() || `EK_TRANSFER_${withdrawal.paymentMethod}_${Date.now()}`;

  const existingSnapshot =
    typeof withdrawal.metricsSnapshot === "object" && withdrawal.metricsSnapshot !== null
      ? (withdrawal.metricsSnapshot as Record<string, any>)
      : {};

  const updated = await prisma.$transaction(async (tx) => {
    const res = await tx.creatorWithdrawal.update({
      where: { id: withdrawalId },
      data: {
        status: WithdrawalStatus.DISBURSED,
        approvedBy: adminId,
        disbursedAt: new Date(),
        transactionRef: effectiveRef,
        metricsSnapshot: {
          ...existingSnapshot,
          transferredAmountEtb: finalAmount,
          transferredAt: new Date().toISOString(),
        },
        ...(options?.notes ? { notes: options.notes.trim() } : {}),
      },
    });

    await tx.auditLog.create({
      data: {
        adminId,
        action: "PAYOUT_DISBURSED",
        targetType: "CreatorWithdrawal",
        targetId: withdrawalId,
        details: {
          amount: finalAmount,
          paymentMethod: withdrawal.paymentMethod,
          transactionRef: effectiveRef,
          disbursedAt: new Date().toISOString(),
        },
      },
    });

    return res;
  });

  await notifyUser(withdrawal.creator.userId, {
    title: "Payout Transferred!",
    message: `Your payout of ETB ${finalAmount.toFixed(2)} via ${methodLabel(withdrawal.paymentMethod)} (${withdrawal.paymentAccount}) has been transferred. Ref: ${effectiveRef}`,
    type: "PAYOUT_DISBURSED",
    entityType: "CreatorWithdrawal",
    entityId: withdrawalId,
  });

  return {
    ...updated,
    amount: Number(updated.amount),
  };
}

export async function rejectPayout(
  adminId: string,
  withdrawalId: string,
  reason: string
) {
  const withdrawal = await prisma.creatorWithdrawal.findUnique({
    where: { id: withdrawalId },
    include: {
      creator: { select: { userId: true, displayName: true } },
    },
  });

  if (!withdrawal) throw new NotFoundError("Withdrawal request not found");
  if (withdrawal.status === WithdrawalStatus.DISBURSED) {
    throw new BadRequestError("Cannot reject an already disbursed withdrawal");
  }
  if (withdrawal.status === WithdrawalStatus.REJECTED) {
    throw new BadRequestError("Withdrawal is already rejected");
  }

  const updated = await prisma.$transaction(async (tx) => {
    const res = await tx.creatorWithdrawal.update({
      where: { id: withdrawalId },
      data: {
        status: WithdrawalStatus.REJECTED,
        rejectionReason: reason,
        approvedBy: adminId,
      },
    });

    await tx.auditLog.create({
      data: {
        adminId,
        action: "PAYOUT_REJECTED",
        targetType: "CreatorWithdrawal",
        targetId: withdrawalId,
        details: {
          amount: Number(withdrawal.amount),
          reason,
          rejectedAt: new Date().toISOString(),
        },
      },
    });

    return res;
  });

  if (Number(withdrawal.amount) > 0) {
    const refundReason = `Refund: Rejected payout request (${reason})`;
    await creditCreator(
      withdrawal.creatorId,
      Number(withdrawal.amount),
      refundReason,
      withdrawal.id
    );
  }

  await notifyUser(withdrawal.creator.userId, {
    title: "Payout Request Rejected",
    message: `Your ${methodLabel(withdrawal.paymentMethod)} payout request was rejected and ETB ${Number(withdrawal.amount).toFixed(2)} was returned to your balance: ${reason}`,
    type: "PAYOUT_REJECTED",
    entityType: "CreatorWithdrawal",
    entityId: withdrawalId,
  });

  return {
    ...updated,
    amount: Number(updated.amount),
  };
}
