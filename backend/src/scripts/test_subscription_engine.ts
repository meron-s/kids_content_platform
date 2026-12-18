import { prisma } from "../config/database";
import * as subscriptionService from "../modules/subscription/subscription.service";
import * as videoService from "../modules/video/video.service";
import { PaymentProvider, MonetizationType } from "@prisma/client";

async function runTests() {
  console.log("=== Testing Subscription & Payment Engine ===");

  // 1. List Plans
  console.log("\n1. Testing listPlans()...");
  const plans = await subscriptionService.listPlans();
  console.log(`Found ${plans.length} active subscription plans:`);
  plans.forEach((p) => console.log(`  - ${p.name} (${p.slug}): ${p.priceEtb} ETB (${p.interval})`));
  if (plans.length < 3) throw new Error("Expected at least 3 active plans");

  // 2. Fetch parent user to test with
  console.log("\n2. Fetching test parent account...");
  const parent = await prisma.parentProfile.findFirst({
    include: { user: true },
  });
  if (!parent) throw new Error("No parent profile found to test with");
  console.log(`Testing with parent: ${parent.fullName} (${parent.userId})`);

  // Clear existing subscriptions and test transactions for clean state
  await prisma.subscription.deleteMany({ where: { parentId: parent.id } });
  await prisma.paymentTransaction.deleteMany({ where: { parentId: parent.id } });

  // 3. Create Checkout Session for Monthly Plan with Telebirr
  console.log("\n3. Testing createCheckoutSession() with TELEBIRR...");
  const monthlyPlan = plans.find((p) => p.slug === "premium-monthly")!;
  const session = await subscriptionService.createCheckoutSession(
    parent.userId,
    monthlyPlan.id,
    PaymentProvider.TELEBIRR,
  );
  console.log("Checkout Session:", {
    reference: session.reference,
    checkoutUrl: session.checkoutUrl,
    amount: session.amount,
  });
  if (!session.reference.startsWith("ETK-SUB")) throw new Error("Invalid reference format");

  // 4. Process Webhook Payment (Simulate Telebirr Server Callback)
  console.log("\n4. Testing processPaymentWebhook() (Telebirr)...");
  const webhookRes = await subscriptionService.processPaymentWebhook(PaymentProvider.TELEBIRR, {
    reference: session.reference,
    status: "COMPLETED",
    providerTxnId: `TB-WEBHOOK-TEST-${Date.now()}`,
  });
  console.log("Webhook Processing Result:", webhookRes);
  if (webhookRes.status !== "COMPLETED" || !webhookRes.subscriptionId) {
    throw new Error("Webhook processing failed to activate subscription");
  }

  // 5. Test Webhook Idempotency (Duplicate Delivery)
  console.log("\n5. Testing Webhook Idempotency...");
  const dupWebhook = await subscriptionService.processPaymentWebhook(PaymentProvider.TELEBIRR, {
    reference: session.reference,
    status: "COMPLETED",
  });
  console.log("Duplicate Webhook Result:", dupWebhook);
  if (!dupWebhook.alreadyProcessed) {
    throw new Error("Idempotency failed: expected alreadyProcessed = true");
  }

  // 6. Test getUserSubscription()
  console.log("\n6. Testing getUserSubscription()...");
  const mySub = await subscriptionService.getUserSubscription(parent.userId);
  console.log("My Subscription:", {
    hasActiveSubscription: mySub.hasActiveSubscription,
    planName: mySub.subscription?.planName,
    daysRemaining: mySub.daysRemaining,
  });
  if (!mySub.hasActiveSubscription || mySub.daysRemaining <= 25) {
    throw new Error("Active subscription verification failed");
  }

  // 7. Test Playback Gating for PREMIUM Content
  console.log("\n7. Testing Playback Gating on PREMIUM video...");
  let video = await prisma.video.findFirst({
    where: { status: "PUBLISHED" },
  });
  if (!video) {
    video = await prisma.video.findFirst();
    if (video) {
      await prisma.video.update({
        where: { id: video.id },
        data: { status: "PUBLISHED" },
      });
    }
  }
  if (!video) throw new Error("No video found in database to test gating");

  // Temporarily set to PREMIUM
  const originalMonetization = video.monetization;
  const originalStatus = video.status;
  await prisma.video.update({
    where: { id: video.id },
    data: { monetization: MonetizationType.PREMIUM, status: "PUBLISHED" },
  });

  try {
    // 7a. User WITH active subscription should be granted access
    const allowedPlayback = await videoService.getPlaybackAuthorization(
      video.id,
      { id: parent.userId, role: "PARENT" },
    );
    console.log("✔ Premium Playback Allowed for Subscriber:", allowedPlayback.playbackUrl ? "Success" : "Failed");

    // 7b. Anonymous / User WITHOUT subscription should be denied
    let denied = false;
    try {
      await videoService.getPlaybackAuthorization(video.id, {
        id: "non-subscriber-user-id",
        role: "PARENT",
      });
    } catch (err: any) {
      if (err.statusCode === 403 && err.details?.reason === "SUBSCRIPTION_REQUIRED") {
        denied = true;
        console.log("✔ Premium Playback Successfully Denied for Non-Subscriber:", err.message);
      } else {
        throw err;
      }
    }
    if (!denied) throw new Error("Premium video was not gated for non-subscriber");
  } finally {
    // Restore video monetization
    await prisma.video.update({
      where: { id: video.id },
      data: { monetization: originalMonetization },
    });
  }

  console.log("\n✔ All Subscription & Payment Engine Tests Passed Successfully! 🚀");
  await prisma.$disconnect();
}

runTests().catch((e) => {
  console.error("❌ Test failed:", e);
  process.exit(1);
});
