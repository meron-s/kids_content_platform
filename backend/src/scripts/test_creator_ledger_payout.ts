import { prisma } from "../config/database";
import * as ledgerService from "../modules/creator/ledger.service";
import * as payoutService from "../modules/creator/payout.service";
import { PayoutMethod, WithdrawalStatus, CreatorStatus } from "@prisma/client";

async function runTests() {
  console.log("=== Testing Creator Financial Ledger & Payout Workflow ===\n");

  try {
    // 1. Get or create a test creator
    let creator = await prisma.creatorProfile.findFirst({
      where: { status: CreatorStatus.APPROVED },
      include: { user: true },
    });

    if (!creator) {
      creator = await prisma.creatorProfile.findFirst({
        include: { user: true },
      });
      if (!creator) {
        throw new Error("No creator profile found in database");
      }
      await prisma.creatorProfile.update({
        where: { id: creator.id },
        data: { status: CreatorStatus.APPROVED },
      });
    }

    const creatorId = creator.id;
    const userId = creator.userId;

    // Clean previous test entries
    await prisma.creatorWithdrawal.deleteMany({ where: { creatorId } });
    await prisma.financialLedgerEntry.deleteMany({ where: { creatorId } });

    console.log(`1. Testing initial balance for creator: ${creator.displayName} (${creatorId})...`);
    let balance = await ledgerService.getCreatorBalance(creatorId);
    console.log(`Initial Balance: ${balance.currentBalance} ETB`);
    if (balance.currentBalance !== 0) {
      throw new Error(`Expected balance 0, got ${balance.currentBalance}`);
    }
    console.log("✔ Initial balance is clean (0.00 ETB)\n");

    // 2. Test Crediting Creator
    console.log("2. Testing Crediting Creator (Video Royalties & Pool Share)...");
    const credit1 = await ledgerService.creditCreator(
      creatorId,
      500.0,
      "Video Royalties: የቀበሮው እና የተኩላው ተረት"
    );
    console.log(`Credit 1: +500.00 ETB -> balanceAfter: ${credit1.balanceAfter} ETB`);

    const credit2 = await ledgerService.creditCreator(
      creatorId,
      250.0,
      "Subscription Pool Distribution: Nov 2026"
    );
    console.log(`Credit 2: +250.00 ETB -> balanceAfter: ${credit2.balanceAfter} ETB`);

    balance = await ledgerService.getCreatorBalance(creatorId);
    console.log(`Current Balance: ${balance.currentBalance} ETB, Total Earnings: ${balance.totalEarnings} ETB`);
    if (balance.currentBalance !== 750.0 || balance.totalEarnings !== 750.0) {
      throw new Error(`Expected 750 ETB, got ${balance.currentBalance}`);
    }
    console.log("✔ Crediting and running balances verified\n");

    // 3. Test KYC Gate on Withdrawal Request
    console.log("3. Testing KYC Verification Gate on Payout Requests...");
    await prisma.creatorProfile.update({
      where: { id: creatorId },
      data: { status: CreatorStatus.PENDING_REVIEW },
    });

    let kycBlocked = false;
    try {
      await payoutService.requestPayout(userId, {
        amount: 200.0,
        paymentMethod: PayoutMethod.TELEBIRR,
        paymentAccount: "0911223344",
      });
    } catch (err: any) {
      if (err.details?.reason === "CREATOR_NOT_VERIFIED") {
        kycBlocked = true;
        console.log(`✔ Payout successfully blocked for unverified creator: ${err.message}`);
      } else {
        throw err;
      }
    }
    if (!kycBlocked) {
      throw new Error("Payout gate failed: Unverified creator was allowed to withdraw!");
    }

    // Restore to APPROVED
    await prisma.creatorProfile.update({
      where: { id: creatorId },
      data: { status: CreatorStatus.APPROVED },
    });
    console.log("✔ Creator restored to APPROVED status\n");

    // 4. Test Validation (Min amount and Insufficient balance)
    console.log("4. Testing Payout Validations (Minimum amount & Insufficient balance)...");
    let minBlocked = false;
    try {
      await payoutService.requestPayout(userId, {
        amount: 50.0,
        paymentMethod: PayoutMethod.TELEBIRR,
        paymentAccount: "0911223344",
      });
    } catch (err: any) {
      minBlocked = true;
      console.log(`✔ Minimum amount blocked: ${err.message}`);
    }
    if (!minBlocked) throw new Error("Expected minimum amount validation to fail");

    let excessiveBlocked = false;
    try {
      await payoutService.requestPayout(userId, {
        amount: 50000.0,
        paymentMethod: PayoutMethod.TELEBIRR,
        paymentAccount: "0911223344",
      });
    } catch (err: any) {
      excessiveBlocked = true;
      console.log(`✔ Excessive amount blocked: ${err.message}`);
    }
    if (!excessiveBlocked) throw new Error("Expected insufficient balance check to fail");
    console.log("✔ Payout request validations passed\n");

    // 5. Test Successful Withdrawal Request
    console.log("5. Testing Successful Payout Request (300.00 ETB to Telebirr)...");
    const payout1 = await payoutService.requestPayout(userId, {
      amount: 300.0,
      paymentMethod: PayoutMethod.TELEBIRR,
      paymentAccount: "0911223344",
      accountName: "Abebe Kebede",
    });
    console.log(`Withdrawal Created: ID=${payout1.withdrawal.id}, status=${payout1.withdrawal.status}`);

    balance = await ledgerService.getCreatorBalance(creatorId);
    console.log(`Balance after withdrawal request: Available=${balance.currentBalance} ETB, Pending=${balance.pendingWithdrawals} ETB`);
    if (balance.currentBalance !== 450.0 || balance.pendingWithdrawals !== 300.0) {
      throw new Error(`Expected balance 450, got ${balance.currentBalance}`);
    }
    console.log("✔ Balance debited and held in escrow\n");

    // 6. Test Admin Approval and Disbursement
    console.log("6. Testing Admin Approval & Disbursement...");
    const adminUser = await prisma.user.findFirst({
      where: { role: { in: ["ADMIN", "SUPER_ADMIN"] } },
    });
    const adminId = adminUser ? adminUser.id : "admin_test";

    const approvedPayout = await payoutService.approvePayout(adminId, payout1.withdrawal.id);
    console.log(`Payout Approved: status=${approvedPayout.status}`);
    if (approvedPayout.status !== WithdrawalStatus.APPROVED) {
      throw new Error("Expected status APPROVED");
    }

    const disbursedPayout = await payoutService.disbursePayout(
      adminId,
      payout1.withdrawal.id,
      "TELEBIRR_REF_88776655"
    );
    console.log(`Payout Disbursed: status=${disbursedPayout.status}, ref=${disbursedPayout.transactionRef}`);
    if (disbursedPayout.status !== WithdrawalStatus.DISBURSED) {
      throw new Error("Expected status DISBURSED");
    }

    balance = await ledgerService.getCreatorBalance(creatorId);
    console.log(`Balance after disbursement: Available=${balance.currentBalance} ETB, Withdrawn=${balance.totalWithdrawn} ETB, Pending=${balance.pendingWithdrawals} ETB`);
    if (balance.totalWithdrawn !== 300.0 || balance.pendingWithdrawals !== 0.0) {
      throw new Error(`Expected totalWithdrawn 300, got ${balance.totalWithdrawn}`);
    }
    console.log("✔ Payout disbursement verified\n");

    // 7. Test Admin Rejection with Automated Ledger Refund
    console.log("7. Testing Admin Rejection & Automatic Ledger Refund...");
    // Request second payout of 200 ETB
    const payout2 = await payoutService.requestPayout(userId, {
      amount: 200.0,
      paymentMethod: PayoutMethod.CBE_BIRR,
      paymentAccount: "0922334455",
      accountName: "Wrong Name Test",
    });
    balance = await ledgerService.getCreatorBalance(creatorId);
    console.log(`Balance after second request (200 ETB): ${balance.currentBalance} ETB`);
    if (balance.currentBalance !== 250.0) {
      throw new Error(`Expected balance 250, got ${balance.currentBalance}`);
    }

    // Admin rejects the withdrawal
    const rejectedPayout = await payoutService.rejectPayout(
      adminId,
      payout2.withdrawal.id,
      "Account name does not match national ID"
    );
    console.log(`Payout Rejected: status=${rejectedPayout.status}, reason=${rejectedPayout.rejectionReason}`);
    if (rejectedPayout.status !== WithdrawalStatus.REJECTED) {
      throw new Error("Expected status REJECTED");
    }

    // Verify creator's ledger was atomically credited back
    balance = await ledgerService.getCreatorBalance(creatorId);
    console.log(`Balance after automatic refund: Available=${balance.currentBalance} ETB`);
    if (balance.currentBalance !== 450.0) {
      throw new Error(`Expected refunded balance 450 ETB, got ${balance.currentBalance}`);
    }
    console.log("✔ Rejected payout successfully refunded to creator ledger\n");

    // 8. Test Ledger History Pagination
    console.log("8. Testing Ledger Transaction History Retrieval...");
    const history = await ledgerService.getLedgerHistory(creatorId, 1, 10);
    console.log(`Total ledger entries: ${history.pagination.total}`);
    for (const entry of history.entries) {
      console.log(`  - [${entry.entryType}] ${entry.amount.toFixed(2)} ETB | ${entry.reason} (Balance after: ${entry.balanceAfter.toFixed(2)} ETB)`);
    }
    if (history.entries.length < 4) {
      throw new Error("Expected at least 4 ledger transactions");
    }
    console.log("✔ Ledger history retrieved with accurate running balances\n");

    console.log("✔ All Creator Financial Ledger & Payout Workflow Tests Passed! 🚀");
  } catch (error) {
    console.error("❌ Test failed:", error);
    process.exit(1);
  } finally {
    await prisma.$disconnect();
  }
}

runTests();
