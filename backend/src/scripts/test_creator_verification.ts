import { prisma } from "../config/database";
import * as verificationService from "../modules/creator/verification.service";
import * as creatorService from "../modules/creator/creator.service";
import * as adminService from "../modules/admin/admin.service";
import { CreatorDocumentType, DocumentStatus, CreatorStatus, VideoStatus } from "@prisma/client";

async function runTests() {
  console.log("=== Testing Creator Identity KYC & Verification Engine ===\n");

  try {
    // 1. Find or create a test creator user
    let creatorProfile = await prisma.creatorProfile.findFirst({
      include: { user: true, videos: true },
    });

    if (!creatorProfile) {
      console.log("Creating test creator...");
      const user = await prisma.user.create({
        data: {
          email: `test_creator_${Date.now()}@ethio-kids.com`,
          passwordHash: "hashed_secret",
          role: "CREATOR",
          status: "ACTIVE",
        },
      });

      creatorProfile = await prisma.creatorProfile.create({
        data: {
          userId: user.id,
          displayName: "Abebe Animations",
          status: CreatorStatus.PENDING_REVIEW,
          country: "ET",
        },
        include: { user: true, videos: true },
      });
    }

    const userId = creatorProfile.userId;
    const creatorId = creatorProfile.id;

    // Reset status to PENDING_REVIEW for clean testing
    await prisma.creatorProfile.update({
      where: { id: creatorId },
      data: { status: CreatorStatus.PENDING_REVIEW },
    });
    await prisma.creatorDocument.deleteMany({
      where: { creatorId },
    });

    console.log(`1. Testing getVerificationStatus() for creator ${creatorProfile.displayName}...`);
    const initialStatus = await verificationService.getVerificationStatus(userId);
    console.log(`Initial Status: isVerified=${initialStatus.isVerified}, status=${initialStatus.status}, docs=${initialStatus.documents.length}`);
    if (initialStatus.isVerified !== false) {
      throw new Error("Expected creator to be unverified initially");
    }
    console.log("✔ Initial verification status correct\n");

    // 2. Find or create a draft video for publishing gate test
    let testVideo = await prisma.video.findFirst({
      where: { creatorId },
    });

    if (!testVideo) {
      testVideo = await prisma.video.create({
        data: {
          creatorId,
          title: "Test Cartoon Episode",
          description: "A fun folklore episode for kids",
          originalStorageKey: "raw/test-video.mp4",
          status: VideoStatus.DRAFT,
        },
      });
    } else {
      await prisma.video.update({
        where: { id: testVideo.id },
        data: {
          originalStorageKey: "raw/test-video.mp4",
          status: VideoStatus.DRAFT,
        },
      });
    }

    console.log("2. Testing Publishing Gate on Unverified Creator...");
    let gateBlocked = false;
    try {
      await creatorService.submitForReview(userId, testVideo.id);
    } catch (err: any) {
      if (err.details?.reason === "CREATOR_NOT_VERIFIED") {
        gateBlocked = true;
        console.log(`✔ Publishing successfully blocked: ${err.message} (Reason: ${err.details.reason})`);
      } else {
        throw err;
      }
    }
    if (!gateBlocked) {
      throw new Error("Publishing gate failed: Unverified creator was allowed to submit video!");
    }
    console.log("");

    // 3. Test uploading KYC documents (National ID & TIN Certificate)
    console.log("3. Testing Document Uploads (National ID & TIN)...");
    const testBase64Image =
      "data:image/jpeg;base64,/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAP//////////////////////////////////////////////////////////////////////////////////////wgALCAABAAEBAREA/8QAFBABAAAAAAAAAAAAAAAAAAAAAP/aAAgBAQABPxA=";

    const natIdRes = await verificationService.uploadDocument(userId, {
      documentType: CreatorDocumentType.NATIONAL_ID,
      mediaData: testBase64Image,
    });
    console.log(`Uploaded National ID: docId=${natIdRes.document.id}, status=${natIdRes.document.status}`);

    const tinRes = await verificationService.uploadDocument(userId, {
      documentType: CreatorDocumentType.TIN_CERTIFICATE,
      mediaData: testBase64Image,
    });
    console.log(`Uploaded TIN Certificate: docId=${tinRes.document.id}, status=${tinRes.document.status}`);

    const statusAfterUpload = await verificationService.getVerificationStatus(userId);
    console.log(`Status after uploads: hasGovId=${statusAfterUpload.hasGovId}, hasTaxDoc=${statusAfterUpload.hasTaxDoc}, totalDocs=${statusAfterUpload.documents.length}`);
    if (!statusAfterUpload.hasGovId || !statusAfterUpload.hasTaxDoc) {
      throw new Error("Missing required documents check");
    }
    console.log("✔ Document uploads verified\n");

    // 4. Test submitVerification()
    console.log("4. Testing submitVerification()...");
    const submitRes = await verificationService.submitVerification(userId);
    console.log(`Submit response: status=${submitRes.status}, message=${submitRes.message}`);
    if (submitRes.status !== CreatorStatus.PENDING_REVIEW) {
      throw new Error(`Expected PENDING_REVIEW but got ${submitRes.status}`);
    }
    console.log("✔ Verification package submitted for admin review\n");

    // 5. Test Admin KYC Approval
    console.log("5. Testing Admin Approval Workflow...");
    const adminUser = await prisma.user.findFirst({
      where: { role: { in: ["ADMIN", "SUPER_ADMIN"] } },
    });
    const adminId = adminUser ? adminUser.id : undefined;

    const approvedCreator = await adminService.approveCreator(creatorId, adminId);
    console.log(`Admin approved creator: status=${approvedCreator.status}`);
    if (approvedCreator.status !== CreatorStatus.APPROVED) {
      throw new Error("Creator status not set to APPROVED");
    }

    const verifiedDocs = await prisma.creatorDocument.findMany({
      where: { creatorId },
    });
    for (const doc of verifiedDocs) {
      if (doc.status !== DocumentStatus.VERIFIED) {
        throw new Error(`Document ${doc.id} not marked VERIFIED (got ${doc.status})`);
      }
    }
    console.log(`✔ All ${verifiedDocs.length} documents marked VERIFIED`);

    if (adminId) {
      const auditLog = await prisma.auditLog.findFirst({
        where: {
          targetId: creatorId,
          action: "CREATOR_KYC_APPROVED",
        },
      });
      if (!auditLog) throw new Error("Expected AuditLog entry for KYC approval");
      console.log("✔ Audit log entry recorded for KYC approval");
    }
    console.log("");

    // 6. Test Publishing Gate for Verified Creator
    console.log("6. Testing Publishing Gate on Verified Creator...");
    const publishedRes = await creatorService.submitForReview(userId, testVideo.id);
    console.log(`✔ Video submitted successfully: status=${publishedRes.status}`);
    if (publishedRes.status !== VideoStatus.PENDING_REVIEW) {
      throw new Error("Expected video status to be PENDING_REVIEW");
    }
    console.log("");

    // 7. Test Admin KYC Rejection
    console.log("7. Testing Admin Rejection Workflow...");
    const rejectedRes = await adminService.rejectCreator(
      creatorId,
      { reason: "ID photograph is blurry or unreadable" },
      adminId
    );
    console.log(`Admin rejected creator: status=${rejectedRes.status}`);
    if (rejectedRes.status !== CreatorStatus.REJECTED) {
      throw new Error("Expected status REJECTED");
    }
    console.log("✔ Rejection workflow and reason recorded successfully\n");

    // Restore to APPROVED for live usage
    await adminService.approveCreator(creatorId, adminId);
    console.log("✔ Restored creator to APPROVED status for ongoing development.");

    console.log("\n✔ All Creator Identity KYC & Verification Tests Passed! 🚀");
  } catch (error) {
    console.error("❌ Test failed:", error);
    process.exit(1);
  } finally {
    await prisma.$disconnect();
  }
}

runTests();
