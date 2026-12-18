import { prisma } from "../config/database";
import * as adminService from "../modules/admin/admin.service";
import * as auditService from "../modules/admin/audit.service";
import bcrypt from "bcryptjs";

async function run() {
  console.log("=== Testing Step 7: Admin Audit Logging & Moderation Workflows ===");

  // 1. Setup or retrieve Admin user
  let admin = await prisma.user.findFirst({
    where: { role: "ADMIN" },
  });

  if (!admin) {
    const passwordHash = await bcrypt.hash("AdminPassword123!", 10);
    admin = await prisma.user.create({
      data: {
        email: `admin_audit_${Date.now()}@ethiokids.com`,
        phone: `+2519${Math.floor(10000000 + Math.random() * 90000000)}`,
        passwordHash,
        role: "ADMIN",
        status: "ACTIVE",
      },
    });
  }
  console.log(`[1] Using Admin User: ${admin.email} (ID: ${admin.id})`);

  // 2. Test Category Management Audit Logging
  console.log("[2] Testing Category Management Audit Logging...");
  const cat = await adminService.createCategory(
    {
      name: `Test Cat ${Date.now()}`,
      description: "Category for audit test",
      ageEligibility: "TODDLER",
    },
    admin.id,
    "192.168.1.1",
  );
  console.log(`  -> Created Category: ${cat.id}`);

  const catCreatedLog = await prisma.auditLog.findFirst({
    where: {
      action: "CATEGORY_CREATED",
      targetId: cat.id,
    },
  });
  if (!catCreatedLog || catCreatedLog.adminId !== admin.id || catCreatedLog.ipAddress !== "192.168.1.1") {
    throw new Error("Failed to find CATEGORY_CREATED audit log or fields mismatch");
  }
  console.log("  -> CATEGORY_CREATED audit log verified!");

  await adminService.updateCategory(
    cat.id,
    { description: "Updated category description" },
    admin.id,
    "192.168.1.1",
  );

  const catUpdatedLog = await prisma.auditLog.findFirst({
    where: {
      action: "CATEGORY_UPDATED",
      targetId: cat.id,
    },
  });
  if (!catUpdatedLog) throw new Error("Failed to find CATEGORY_UPDATED audit log");
  console.log("  -> CATEGORY_UPDATED audit log verified!");

  await adminService.deleteCategory(cat.id, admin.id, "192.168.1.1");
  const catDeletedLog = await prisma.auditLog.findFirst({
    where: {
      action: "CATEGORY_DELETED",
      targetId: cat.id,
    },
  });
  if (!catDeletedLog) throw new Error("Failed to find CATEGORY_DELETED audit log");
  console.log("  -> CATEGORY_DELETED audit log verified!");

  // 3. Test Video Moderation Audit Logging
  console.log("[3] Testing Video Moderation Audit Logging...");
  // Create a creator & video for moderation
  let creator = await prisma.creatorProfile.findFirst();
  if (!creator) {
    const creatorUser = await prisma.user.create({
      data: {
        email: `creator_test_${Date.now()}@ethiokids.com`,
        phone: `+2519${Math.floor(10000000 + Math.random() * 90000000)}`,
        passwordHash: "hash",
        role: "CREATOR",
        status: "ACTIVE",
        creatorProfile: {
          create: {
            displayName: "Test Creator",
            country: "Ethiopia",
            status: "APPROVED",
          },
        },
      },
      include: { creatorProfile: true },
    });
    creator = creatorUser.creatorProfile!;
  }

  const video = await prisma.video.create({
    data: {
      creatorId: creator.id,
      title: `Moderation Test Video ${Date.now()}`,
      description: "Test video description",
      status: "PENDING_REVIEW",
      ageBand: "TODDLER",
      durationSec: 120,
    },
  });
  console.log(`  -> Created Pending Video: ${video.id}`);

  // Test Approval
  await adminService.approveVideo(video.id, admin.id, "10.0.0.50");
  const approvedVideo = await prisma.video.findUnique({ where: { id: video.id } });
  if (approvedVideo?.status !== "PUBLISHED") {
    throw new Error(`Expected video to be PUBLISHED, got ${approvedVideo?.status}`);
  }

  const videoApprovedLog = await prisma.auditLog.findFirst({
    where: {
      action: "VIDEO_APPROVED",
      targetId: video.id,
    },
  });
  if (!videoApprovedLog || videoApprovedLog.ipAddress !== "10.0.0.50") {
    throw new Error("Failed to find VIDEO_APPROVED audit log with correct IP");
  }
  console.log("  -> VIDEO_APPROVED audit log verified!");

  // Test Rejection
  await adminService.rejectVideo(video.id, "Violates age-appropriateness guidelines", admin.id, "10.0.0.50");
  const rejectedVideo = await prisma.video.findUnique({ where: { id: video.id } });
  if (rejectedVideo?.status !== "REJECTED") {
    throw new Error(`Expected video to be REJECTED, got ${rejectedVideo?.status}`);
  }

  const videoRejectedLog = await prisma.auditLog.findFirst({
    where: {
      action: "VIDEO_REJECTED",
      targetId: video.id,
    },
  });
  if (!videoRejectedLog) throw new Error("Failed to find VIDEO_REJECTED audit log");
  console.log("  -> VIDEO_REJECTED audit log verified!");

  // Test Video Metadata Update
  await adminService.updateVideo(video.id, { title: "Updated Moderation Title" }, admin.id, "10.0.0.50");
  const videoUpdatedLog = await prisma.auditLog.findFirst({
    where: {
      action: "VIDEO_UPDATED",
      targetId: video.id,
    },
  });
  if (!videoUpdatedLog) throw new Error("Failed to find VIDEO_UPDATED audit log");
  console.log("  -> VIDEO_UPDATED audit log verified!");

  // 4. Test User Moderation Audit Logging
  console.log("[4] Testing User Moderation Audit Logging...");
  const targetUser = await prisma.user.create({
    data: {
      email: `target_user_${Date.now()}@ethiokids.com`,
      phone: `+2519${Math.floor(10000000 + Math.random() * 90000000)}`,
      passwordHash: "hash",
      role: "PARENT",
      status: "ACTIVE",
    },
  });

  await adminService.updateUserStatus(targetUser.id, { status: "SUSPENDED" }, admin.id, "172.16.0.2");
  const suspendedUser = await prisma.user.findUnique({ where: { id: targetUser.id } });
  if (suspendedUser?.status !== "SUSPENDED") {
    throw new Error("User status was not updated to SUSPENDED");
  }

  const userStatusLog = await prisma.auditLog.findFirst({
    where: {
      action: "USER_STATUS_UPDATED",
      targetId: targetUser.id,
    },
  });
  if (!userStatusLog || (userStatusLog.details as any)?.newStatus !== "SUSPENDED") {
    throw new Error("Failed to find USER_STATUS_UPDATED audit log with details");
  }
  console.log("  -> USER_STATUS_UPDATED audit log verified!");

  await adminService.updateUser(targetUser.id, { phone: "+251911998877" }, admin.id, "172.16.0.2");
  const userUpdatedLog = await prisma.auditLog.findFirst({
    where: {
      action: "USER_UPDATED",
      targetId: targetUser.id,
    },
  });
  if (!userUpdatedLog) throw new Error("Failed to find USER_UPDATED audit log");
  console.log("  -> USER_UPDATED audit log verified!");

  // 5. Test Video Report Moderation Audit Logging
  console.log("[5] Testing Video Report Moderation Audit Logging...");
  const report = await prisma.videoReport.create({
    data: {
      videoId: video.id,
      userId: targetUser.id,
      reason: "INAPPROPRIATE_CONTENT",
      details: "Test report for audit",
      status: "PENDING",
    },
  });

  await adminService.resolveVideoReport(
    report.id,
    { status: "RESOLVED", adminNotes: "Investigated and resolved by safety team" },
    admin.id,
    "127.0.0.1",
  );

  const reportLog = await prisma.auditLog.findFirst({
    where: {
      action: "REPORT_RESOLVED",
      targetId: report.id,
    },
  });
  if (!reportLog || (reportLog.details as any)?.status !== "RESOLVED") {
    throw new Error("Failed to find REPORT_RESOLVED audit log");
  }
  console.log("  -> REPORT_RESOLVED audit log verified!");

  // 6. Test Audit Log Query & Filtering Service
  console.log("[6] Testing Audit Log Query Service...");
  const listResult = await auditService.listAuditLogs({
    adminId: admin.id,
    page: 1,
    limit: 5,
  });

  if (!listResult.auditLogs || listResult.auditLogs.length === 0) {
    throw new Error("Expected listAuditLogs to return audit records");
  }
  if (!listResult.pagination || listResult.pagination.total < 5) {
    throw new Error(`Expected at least 5 audit logs, found ${listResult.pagination.total}`);
  }
  console.log(`  -> Retrieved ${listResult.auditLogs.length} logs (Total in DB: ${listResult.pagination.total})`);

  // Test filter by action
  const actionFilterResult = await auditService.listAuditLogs({
    action: "VIDEO_APPROVED",
  });
  if (actionFilterResult.auditLogs.length === 0) {
    throw new Error("Expected listAuditLogs with action='VIDEO_APPROVED' to return records");
  }
  console.log(`  -> Action filtered search passed (${actionFilterResult.auditLogs.length} records)!`);

  // Test getById
  const singleLog = await auditService.getAuditLogById(videoApprovedLog.id);
  if (!singleLog || !singleLog.admin) {
    throw new Error("Expected getAuditLogById to return log with admin relation");
  }
  console.log(`  -> getAuditLogById verified for ID: ${singleLog.id}`);

  // Cleanup temporary test data
  console.log("[7] Cleaning up test records...");
  await prisma.videoReport.deleteMany({ where: { id: report.id } });
  await prisma.video.deleteMany({ where: { id: video.id } });
  await prisma.user.deleteMany({ where: { id: targetUser.id } });
  console.log("  -> Cleanup complete.");

  console.log("\n=======================================================");
  console.log(" ALL STEP 7 ADMIN AUDIT & MODERATION TESTS PASSED 100%!");
  console.log("=======================================================\n");
}

run()
  .catch((e) => {
    console.error("Test failed with error:", e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
