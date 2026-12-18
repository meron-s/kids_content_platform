import { PrismaClient, PaymentProvider, PaymentStatus, ContentProductType } from "@prisma/client";
import bcrypt from "bcryptjs";
import * as shopService from "../modules/shop/shop.service";
import * as ledgerService from "../modules/creator/ledger.service";

const prisma = new PrismaClient();

async function runTests() {
  console.log("=== Testing Content Shop Marketplace Engine ===");

  try {
    // 1. Test Products Listing
    console.log("\n1. Testing Product Catalog Listing...");
    const products = await shopService.listProducts();
    console.log(`Found ${products.length} products in shop catalog.`);
    if (products.length === 0) {
      throw new Error("No products found in shop catalog");
    }
    const targetProduct = products[0];
    console.log(`✔ Target product selected: "${targetProduct.title}" (${targetProduct.priceEtb} ETB)`);

    // 2. Test Get Product Details
    console.log("\n2. Testing Product Details Retrieval...");
    const detail = await shopService.getProductById(targetProduct.id);
    if (detail.id !== targetProduct.id || detail.priceEtb !== targetProduct.priceEtb) {
      throw new Error("Product detail mismatch");
    }
    console.log(`✔ Product details retrieved successfully: ${detail.itemCount} items included.`);

    // 3. Setup Test Parent & Creator
    console.log("\n3. Setting up Test Parent & Creator...");
    let testParent = await prisma.user.findFirst({
      where: { email: "parent.shop.test@ethio-kids.com" },
      include: { parentProfile: true },
    });

    const pinHash = await bcrypt.hash("1234", 10);

    if (!testParent) {
      testParent = await prisma.user.create({
        data: {
          email: "parent.shop.test@ethio-kids.com",
          passwordHash: "dummy-hash",
          role: "PARENT",
          status: "ACTIVE",
          parentProfile: {
            create: {
              fullName: "Test Shop Parent",
              parentPinHash: pinHash,
            },
          },
        },
        include: { parentProfile: true },
      });
    } else {
      await prisma.parentProfile.update({
        where: { id: testParent.parentProfile!.id },
        data: { parentPinHash: pinHash },
      });
    }

    const parentProfileId = testParent.parentProfile!.id;
    console.log(`✔ Test Parent ready: ID=${parentProfileId}`);

    // Ensure a creator profile exists for the product
    let testCreator = await prisma.creatorProfile.findFirst({
      where: { status: "APPROVED" },
    });

    if (!testCreator) {
      const creatorUser = await prisma.user.create({
        data: {
          email: `creator.shop.${Date.now()}@ethio-kids.com`,
          passwordHash: "dummy-hash",
          role: "CREATOR",
          status: "ACTIVE",
          creatorProfile: {
            create: {
              displayName: "Ethio Animators Studio",
              status: "APPROVED",
              paymentPref: "TELEBIRR",
              paymentAccount: "0912345678",
            },
          },
        },
        include: { creatorProfile: true },
      });
      testCreator = creatorUser.creatorProfile!;
    }

    // Attach creator to product if not already attached
    await prisma.contentProduct.update({
      where: { id: targetProduct.id },
      data: { creatorId: testCreator.id },
    });
    console.log(`✔ Associated Creator ID=${testCreator.id} with product "${targetProduct.title}"`);

    // Clean up any prior test purchases/transactions for this test parent & product
    await prisma.contentPurchase.deleteMany({
      where: {
        parentId: parentProfileId,
        productId: targetProduct.id,
      },
    });

    // 4. Test Parent PIN Verification
    console.log("\n4. Testing Parent PIN Security Gate...");
    let pinPassed = false;
    try {
      await shopService.verifyParentPin(testParent.id, "9999");
    } catch (err: any) {
      if (err.statusCode === 403) {
        pinPassed = true;
      }
    }
    if (!pinPassed) {
      throw new Error("Invalid PIN should have been rejected with 403 Forbidden");
    }
    const validPinResult = await shopService.verifyParentPin(testParent.id, "1234");
    if (!validPinResult) {
      throw new Error("Valid PIN 1234 should have succeeded");
    }
    console.log("✔ Parent PIN verification enforced and validated");

    // 5. Test Standalone Purchase Initiation
    console.log("\n5. Testing Purchase Initiation via Telebirr...");
    const checkoutSession = await shopService.initiateProductPurchase(testParent.id, {
      productId: targetProduct.id,
      provider: PaymentProvider.TELEBIRR,
      parentPin: "1234",
    });

    if (!checkoutSession.reference.startsWith("ETK-SHOP-")) {
      throw new Error(`Unexpected transaction reference prefix: ${checkoutSession.reference}`);
    }
    console.log(`✔ Checkout initiated: Ref=${checkoutSession.reference}, Provider=${checkoutSession.provider}, Amount=${checkoutSession.amount} ETB`);

    // Verify Pending Transaction created
    const pendingTxn = await prisma.paymentTransaction.findUnique({
      where: { reference: checkoutSession.reference },
    });
    if (!pendingTxn || pendingTxn.status !== PaymentStatus.PENDING) {
      throw new Error("PaymentTransaction record not created in PENDING state");
    }
    console.log("✔ PaymentTransaction created with status PENDING");

    // Check creator initial ledger balance
    const creatorInitialBalance = await ledgerService.getCreatorBalance(testCreator.id);
    console.log(`Creator balance before purchase: ${creatorInitialBalance.currentBalance} ETB`);

    // 6. Test Webhook Processing & Automated Royalty Crediting (70%)
    console.log("\n6. Testing Payment Confirmation Webhook & Royalty Distribution...");
    const webhookResult = await shopService.processShopPaymentWebhook(
      PaymentProvider.TELEBIRR,
      {
        reference: checkoutSession.reference,
        status: "COMPLETED",
        providerTxnId: `TB-SIM-${Date.now()}`,
        rawPayload: { simulated: true },
      },
    );

    if (webhookResult.status !== "COMPLETED" || !webhookResult.purchaseId) {
      throw new Error("Webhook processing did not complete purchase entitlement");
    }
    console.log(`✔ Purchase completed: Purchase ID=${webhookResult.purchaseId}`);

    // Verify creator received 70% share
    const expectedRoyalty = Number((Number(targetProduct.priceEtb) * 0.70).toFixed(2));
    const creatorAfterBalance = await ledgerService.getCreatorBalance(testCreator.id);
    const balanceDiff = Number((creatorAfterBalance.currentBalance - creatorInitialBalance.currentBalance).toFixed(2));

    console.log(`Creator balance after purchase: ${creatorAfterBalance.currentBalance} ETB (Earned: ${balanceDiff} ETB)`);
    if (balanceDiff !== expectedRoyalty) {
      throw new Error(`Creator royalty mismatch: expected ${expectedRoyalty} ETB, got ${balanceDiff} ETB`);
    }
    console.log(`✔ Creator automatically received 70% royalty credit (${expectedRoyalty} ETB) in financial ledger`);

    // 7. Test Video Streaming Entitlement without Full Subscription
    console.log("\n7. Testing Video Playback Entitlement for Purchased Product...");
    // Check if parent has any active subscription
    const hasSub = await prisma.subscription.findFirst({
      where: {
        parentId: parentProfileId,
        status: "ACTIVE",
        endDate: { gt: new Date() },
      },
    });
    if (hasSub) {
      // Deactivate subscription for test purity
      await prisma.subscription.update({
        where: { id: hasSub.id },
        data: { status: "EXPIRED" },
      });
    }

    // If product has itemIds, verify video access
    if (targetProduct.itemIds.length > 0) {
      const testVideoId = targetProduct.itemIds[0];
      const hasPurchasedAccess = await shopService.hasPurchasedVideo(parentProfileId, testVideoId);
      if (!hasPurchasedAccess) {
        throw new Error(`Parent should have purchased access to video ${testVideoId}`);
      }
      console.log(`✔ Verified parent has authorized access to video ${testVideoId} through purchased bundle without active subscription`);
    }

    // 8. Test Duplicate Purchase Prevention
    console.log("\n8. Testing Duplicate Purchase Prevention...");
    let duplicatePrevented = false;
    try {
      await shopService.initiateProductPurchase(testParent.id, {
        productId: targetProduct.id,
        provider: PaymentProvider.CBE_BIRR,
        parentPin: "1234",
      });
    } catch (err: any) {
      if (err.statusCode === 400 && err.message.includes("already own")) {
        duplicatePrevented = true;
      }
    }
    if (!duplicatePrevented) {
      throw new Error("Duplicate purchase was not rejected as expected");
    }
    console.log("✔ Duplicate purchase attempt blocked with HTTP 400 Bad Request");

    // 9. Test Parent Purchased Library Retrieval
    console.log("\n9. Testing Parent Purchases Retrieval...");
    const purchases = await shopService.listParentPurchases(testParent.id);
    if (purchases.length === 0 || purchases[0].productId !== targetProduct.id) {
      throw new Error("Parent purchases listing failed to return purchased item");
    }
    console.log(`✔ Parent library retrieved: ${purchases.length} items owned.`);

    console.log("\n✔ All Content Shop Marketplace Tests Passed! 🚀");
  } catch (error) {
    console.error("❌ Test failed:", error);
    process.exit(1);
  } finally {
    await prisma.$disconnect();
  }
}

runTests();
