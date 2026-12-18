import assert from "node:assert/strict";
import { PaymentProvider, PaymentStatus } from "@prisma/client";
import { env } from "../config/env";
import { prisma } from "../config/database";
import { verifyReceiptImageWithLinksEt } from "../modules/payment/links-et.service";
import * as subscriptionService from "../modules/subscription/subscription.service";

async function runTests() {
  console.log("=== Testing Links.et Verification & Payment Flow ===");

  const origApiKey = env.LINKS_ET_API_KEY;
  (env as any).LINKS_ET_API_KEY = "vk_live_test_mock_key";

  try {
    // 1. Rejects receipt paid to wrong receiver
    const wrongReceiverFetch = (async () =>
      new Response(
        JSON.stringify({
          ok: true,
          receiverCheck: { match: false, account: "mismatch", name: "mismatch" },
          amountCheck: { match: true, result: "exact", expected: 199, paid: 199, difference: 0 },
          upstream: {
            result: {
              ok: true,
              resolvedUrl: "https://transactioninfo.ethiotelecom.et/receipt/SECRET_SHOULD_NOT_LEAK",
              receipt: { source: "telebirr-html", reference: "TX1001" },
              history: { checkedBefore: false },
            },
          },
        }),
        { status: 200, headers: { "content-type": "application/json" } },
      )) as unknown as typeof fetch;

    await assert.rejects(
      () =>
        verifyReceiptImageWithLinksEt({
          imageBase64: "data:image/jpeg;base64,/9j/4AAQSkZJRg==",
          provider: PaymentProvider.TELEBIRR,
          expectedAccount: "0911223344",
          expectedName: "Ethio Kids",
          expectedAmount: 199,
          fetchImpl: wrongReceiverFetch,
        }),
      (err: any) => err?.statusCode === 400 && !String(err?.message).includes("SECRET_SHOULD_NOT_LEAK"),
    );

    // 2. Rejects underpaid receipt
    const underpaidFetch = (async () =>
      new Response(
        JSON.stringify({
          ok: true,
          receiverCheck: { match: true, account: "match", name: "match" },
          amountCheck: { match: false, result: "under", expected: 199, paid: 50, difference: -149 },
          upstream: {
            result: {
              ok: true,
              receipt: { source: "telebirr-html", reference: "TX1002" },
              history: { checkedBefore: false },
            },
          },
        }),
        { status: 200, headers: { "content-type": "application/json" } },
      )) as unknown as typeof fetch;

    await assert.rejects(
      () =>
        verifyReceiptImageWithLinksEt({
          imageBase64: "AAAA",
          provider: PaymentProvider.TELEBIRR,
          expectedAccount: "0911223344",
          expectedAmount: 199,
          fetchImpl: underpaidFetch,
        }),
      (err: any) => err?.statusCode === 400 && String(err?.message).includes("50 ETB"),
    );

    // 3. Rejects provider mismatch (CBE screenshot uploaded under Telebirr)
    const wrongSourceFetch = (async () =>
      new Response(
        JSON.stringify({
          ok: true,
          receiverCheck: { match: true },
          amountCheck: { match: true, result: "exact", expected: 199, paid: 199 },
          upstream: {
            result: {
              ok: true,
              receipt: { source: "cbe-pdf", reference: "FT25001" },
              history: { checkedBefore: false },
            },
          },
        }),
        { status: 200, headers: { "content-type": "application/json" } },
      )) as unknown as typeof fetch;

    await assert.rejects(
      () =>
        verifyReceiptImageWithLinksEt({
          imageBase64: "AAAA",
          provider: PaymentProvider.TELEBIRR,
          expectedAccount: "0911223344",
          expectedAmount: 199,
          fetchImpl: wrongSourceFetch,
        }),
      (err: any) => err?.statusCode === 400 && String(err?.message).includes("Telebirr"),
    );

    // 4. Accepts verified CBE receipt cleanly and flags checkedBefore accurately
    const validCbeFetch = (async (_url: any, init: any) => {
      const sentBody = JSON.parse(String(init?.body || "{}"));
      assert.equal(sentBody.images[0].imageBase64, "AAAA");
      assert.equal(sentBody.expect.receiverAccount, "1000123456789");
      assert.equal(sentBody.expect.amount, 199);

      return new Response(
        JSON.stringify({
          ok: true,
          receiverCheck: { match: true, account: "match", name: "match" },
          amountCheck: { match: true, result: "exact", expected: 199, paid: 199, difference: 0 },
          detector: { reference: "FT25002ABC" },
          upstream: {
            result: {
              ok: true,
              receipt: { source: "cbe-pdf", reference: "FT25002ABC" },
              history: { checkedBefore: false },
            },
          },
        }),
        { status: 200, headers: { "content-type": "application/json" } },
      );
    }) as unknown as typeof fetch;

    const validRes = await verifyReceiptImageWithLinksEt({
      imageBase64: "data:image/png;base64,AAAA",
      provider: PaymentProvider.CBE_BIRR,
      expectedAccount: "1000123456789",
      expectedName: "Ethio Kids PLC",
      expectedAmount: 199,
      fetchImpl: validCbeFetch,
    });
    assert.equal(validRes.verified, true);
    assert.equal(validRes.receiptSource, "cbe-pdf");
    assert.equal(validRes.providerRef, "FT25002ABC");
    assert.equal(validRes.checkedBefore, false);

    // 5. Rejects subscription activation when admin account is not configured
    const origParentFind = prisma.parentProfile.findUnique;
    const origPlanFind = prisma.subscriptionPlan.findUnique;
    const origSettingsFind = prisma.paymentSettings.findUnique;

    try {
      (prisma.parentProfile as any).findUnique = async () => ({ id: "p-1", userId: "u-1" });
      (prisma.subscriptionPlan as any).findUnique = async () => ({
        id: "plan-1",
        name: "Monthly Pass",
        slug: "monthly",
        interval: "MONTHLY",
        priceEtb: 199,
        isActive: true,
      });
      (prisma.paymentSettings as any).findUnique = async () => ({
        id: "default",
        telebirrAccount: "",
        telebirrAccountName: "",
        cbeAccount: "",
        cbeAccountName: "",
      });

      await assert.rejects(
        () =>
          subscriptionService.verifyReceiptAndActivateSubscription("u-1", {
            planId: "plan-1",
            provider: PaymentProvider.TELEBIRR,
            imageBase64: "AAAA",
          }),
        (err: any) =>
          err?.statusCode === 400 &&
          String(err?.message).includes("not configured by admin"),
      );
    } finally {
      (prisma.parentProfile as any).findUnique = origParentFind;
      (prisma.subscriptionPlan as any).findUnique = origPlanFind;
      (prisma.paymentSettings as any).findUnique = origSettingsFind;
    }

    // 6. Sanitizes upstream URLs from error messages
    const urlLeakFetch = (async () =>
      new Response(
        JSON.stringify({
          ok: false,
          error: "Failed fetching https://transactioninfo.ethiotelecom.et/receipt/SECRET123",
        }),
        { status: 400, headers: { "content-type": "application/json" } },
      )) as unknown as typeof fetch;

    await assert.rejects(
      () =>
        verifyReceiptImageWithLinksEt({
          imageBase64: "AAAA",
          provider: PaymentProvider.TELEBIRR,
          expectedAmount: 199,
          fetchImpl: urlLeakFetch,
        }),
      (err: any) => !String(err?.message).includes("SECRET123"),
    );

    console.log("✅ All Links.et receipt verification & security checks passed!");
  } finally {
    (env as any).LINKS_ET_API_KEY = origApiKey;
  }
}

runTests().catch((err) => {
  console.error("❌ Links.et verification test failed:", err);
  process.exit(1);
});
