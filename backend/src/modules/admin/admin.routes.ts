import { Router } from "express";
import * as adminController from "./admin.controller";
import * as payoutController from "../creator/payout.controller";
import { authenticate, requireRoles } from "../../middlewares/auth.middleware";
import { validate } from "../../middlewares/validate.middleware";
import {
  listUsersQuerySchema,
  userIdParamSchema,
  updateUserStatusSchema,
  grantUserSubscriptionSchema,
  revokeUserSubscriptionSchema,
  listCreatorsQuerySchema,
  creatorIdParamSchema,
  rejectCreatorSchema,
  createCategorySchema,
  updateCategorySchema,
  categoryIdParamSchema,
} from "./admin.schema";

const router = Router();

router.use(authenticate, requireRoles("ADMIN", "SUPER_ADMIN", "MODERATOR"));

router.get("/dashboard", adminController.getDashboard);

// Video Category Management (Admin)
router.get("/categories", adminController.getCategoriesHandler);
router.post(
  "/categories",
  validate(createCategorySchema),
  adminController.createCategoryHandler,
);
router.put(
  "/categories/:id",
  validate(updateCategorySchema),
  adminController.updateCategoryHandler,
);
router.delete(
  "/categories/:id",
  validate(categoryIdParamSchema),
  adminController.deleteCategoryHandler,
);

// Avatar Configuration Management (Admin)
router.get("/avatars", adminController.getAvatarsHandler);
router.post("/avatars", adminController.createAvatarHandler);
router.put("/avatars/:id", adminController.updateAvatarHandler);
router.delete("/avatars/:id", adminController.deleteAvatarHandler);

// Subscription Plan Pricing Management (Admin - Birr & Dollar)
router.get("/plans", adminController.getSubscriptionPlansHandler);
router.put("/plans/:id", adminController.updateSubscriptionPlanHandler);

// Platform Receiving Payment Accounts (Telebirr, CBE & International)
router.get("/payment-settings", adminController.getPaymentSettingsHandler);
router.put("/payment-settings", adminController.updatePaymentSettingsHandler);
router.get("/payment-receipts", adminController.getPaymentReceiptsHandler);
router.post("/payment-receipts/:id/approve", adminController.approvePaymentReceiptHandler);
router.post("/payment-receipts/:id/reject", adminController.rejectPaymentReceiptHandler);

router.get("/users", validate(listUsersQuerySchema), adminController.getUsers);
router.get("/users/:id", validate(userIdParamSchema), adminController.getUser);
router.put(
  "/users/:id/status",
  validate(updateUserStatusSchema),
  adminController.changeUserStatus,
);
router.post(
  "/users/:id/subscription",
  validate(grantUserSubscriptionSchema),
  adminController.grantUserSubscription,
);
router.post(
  "/users/:id/subscription/revoke",
  validate(revokeUserSubscriptionSchema),
  adminController.revokeUserSubscription,
);

router.get(
  "/creators",
  validate(listCreatorsQuerySchema),
  adminController.getCreators,
);
router.get(
  "/creators/verification",
  adminController.getCreatorVerificationsHandler,
);
router.get("/creators/:id", adminController.getCreatorByIdHandler);
router.post(
  "/creators/:id/approve",
  validate(creatorIdParamSchema),
  adminController.approveCreatorHandler,
);
router.post(
  "/creators/:id/reject",
  validate(rejectCreatorSchema),
  adminController.rejectCreatorHandler,
);
router.put("/creators/:id", adminController.updateCreatorHandler);
router.put("/users/:id", adminController.updateUserHandler);

// Video Moderation
router.get("/videos", adminController.getVideosHandler);
router.get("/videos/:id", adminController.getVideoHandler);
router.put("/videos/:id", adminController.updateVideoHandler);
router.post("/videos/:id/approve", adminController.approveVideoHandler);
router.post("/videos/:id/reject", adminController.rejectVideoHandler);

// Child Safety Moderation & Reports
router.get("/reports", adminController.getVideoReportsHandler);
router.patch("/reports/:id", adminController.resolveVideoReportHandler);

// Creator Payout & Withdrawal Management (Admin)
router.get("/payouts", payoutController.listAllPayoutsHandler);
router.get("/payouts/settings", payoutController.getMonetizationSettingsHandler);
router.put("/payouts/settings", payoutController.updateMonetizationSettingsHandler);
router.get("/payouts/creators", payoutController.listCreatorsMonetizationHandler);
router.post("/payouts/credit-earnings", payoutController.adminCreditEarningsHandler);
router.post("/payouts/pay-creator", payoutController.adminPayCreatorHandler);
router.post("/payouts/:id/approve", payoutController.approvePayoutHandler);
router.post("/payouts/:id/disburse", payoutController.disbursePayoutHandler);
router.post("/payouts/:id/reject", payoutController.rejectPayoutHandler);

// Admin Audit Logging
router.get("/audit-logs", adminController.getAuditLogsHandler);
router.get("/audit-logs/:id", adminController.getAuditLogByIdHandler);

export const adminModuleRoutes = router;
