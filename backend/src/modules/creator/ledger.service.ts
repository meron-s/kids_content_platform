import { prisma } from "../../config/database";
import { BadRequestError, NotFoundError } from "../../errors/app-error";
import { LedgerEntryType, Prisma } from "@prisma/client";

export interface BalanceSummary {
  creatorId: string;
  currentBalance: number;
  totalEarnings: number;
  totalWithdrawn: number;
  pendingWithdrawals: number;
  currency: string;
}

/**
 * Returns the current balance and earnings summary for a creator.
 */
export async function getCreatorBalance(creatorId: string): Promise<BalanceSummary> {
  const creator = await prisma.creatorProfile.findUnique({
    where: { id: creatorId },
  });

  if (!creator) {
    throw new NotFoundError("Creator profile not found");
  }

  // Get the latest ledger entry to read running balanceAfter
  const latestEntry = await prisma.financialLedgerEntry.findFirst({
    where: { creatorId },
    orderBy: { createdAt: "desc" },
  });

  const currentBalance = latestEntry ? Number(latestEntry.balanceAfter) : 0;

  // Aggregate total lifetime earnings (all CREDIT entries)
  const creditAgg = await prisma.financialLedgerEntry.aggregate({
    where: {
      creatorId,
      entryType: LedgerEntryType.CREDIT,
    },
    _sum: { amount: true },
  });
  const totalEarnings = creditAgg._sum.amount ? Number(creditAgg._sum.amount) : 0;

  // Aggregate completed disbursements
  const disbursedAgg = await prisma.creatorWithdrawal.aggregate({
    where: {
      creatorId,
      status: "DISBURSED",
    },
    _sum: { amount: true },
  });
  const totalWithdrawn = disbursedAgg._sum.amount ? Number(disbursedAgg._sum.amount) : 0;

  // Aggregate pending withdrawals in review
  const pendingAgg = await prisma.creatorWithdrawal.aggregate({
    where: {
      creatorId,
      status: { in: ["PENDING", "APPROVED"] },
    },
    _sum: { amount: true },
  });
  const pendingWithdrawals = pendingAgg._sum.amount ? Number(pendingAgg._sum.amount) : 0;

  return {
    creatorId,
    currentBalance: Math.max(0, currentBalance),
    totalEarnings,
    totalWithdrawn,
    pendingWithdrawals,
    currency: "ETB",
  };
}

/**
 * Atomically credits a creator's ledger with an auditable running balance.
 */
export async function creditCreator(
  creatorId: string,
  amount: number,
  reason: string,
  referenceId?: string
) {
  if (amount <= 0) {
    throw new BadRequestError("Credit amount must be greater than zero");
  }

  return prisma.$transaction(async (tx) => {
    const latest = await tx.financialLedgerEntry.findFirst({
      where: { creatorId },
      orderBy: { createdAt: "desc" },
    });

    const previousBalance = latest ? Number(latest.balanceAfter) : 0;
    const balanceAfter = Number((previousBalance + amount).toFixed(2));

    const entry = await tx.financialLedgerEntry.create({
      data: {
        creatorId,
        entryType: LedgerEntryType.CREDIT,
        amount: new Prisma.Decimal(amount.toFixed(2)),
        currency: "ETB",
        reason,
        referenceId,
        balanceAfter: new Prisma.Decimal(balanceAfter.toFixed(2)),
      },
    });

    return entry;
  });
}

/**
 * Atomically debits a creator's ledger, ensuring non-negative balances.
 */
export async function debitCreator(
  creatorId: string,
  amount: number,
  reason: string,
  referenceId?: string
) {
  if (amount <= 0) {
    throw new BadRequestError("Debit amount must be greater than zero");
  }

  return prisma.$transaction(async (tx) => {
    const latest = await tx.financialLedgerEntry.findFirst({
      where: { creatorId },
      orderBy: { createdAt: "desc" },
    });

    const previousBalance = latest ? Number(latest.balanceAfter) : 0;
    if (previousBalance < amount) {
      throw new BadRequestError(
        `Insufficient balance. Available: ${previousBalance.toFixed(2)} ETB, Requested: ${amount.toFixed(2)} ETB`
      );
    }

    const balanceAfter = Number((previousBalance - amount).toFixed(2));

    const entry = await tx.financialLedgerEntry.create({
      data: {
        creatorId,
        entryType: LedgerEntryType.DEBIT,
        amount: new Prisma.Decimal(amount.toFixed(2)),
        currency: "ETB",
        reason,
        referenceId,
        balanceAfter: new Prisma.Decimal(balanceAfter.toFixed(2)),
      },
    });

    return entry;
  });
}

/**
 * Lists paginated ledger transactions for a creator.
 */
export async function getLedgerHistory(
  creatorId: string,
  page = 1,
  limit = 20
) {
  const safePage = Math.max(1, page);
  const safeLimit = Math.min(100, Math.max(1, limit));
  const skip = (safePage - 1) * safeLimit;

  const [entries, total] = await Promise.all([
    prisma.financialLedgerEntry.findMany({
      where: { creatorId },
      orderBy: { createdAt: "desc" },
      skip,
      take: safeLimit,
    }),
    prisma.financialLedgerEntry.count({
      where: { creatorId },
    }),
  ]);

  return {
    entries: entries.map((e) => ({
      id: e.id,
      creatorId: e.creatorId,
      entryType: e.entryType,
      amount: Number(e.amount),
      currency: e.currency,
      reason: e.reason,
      referenceId: e.referenceId,
      balanceAfter: Number(e.balanceAfter),
      createdAt: e.createdAt,
    })),
    pagination: {
      page: safePage,
      limit: safeLimit,
      total,
      totalPages: Math.ceil(total / safeLimit),
    },
  };
}
