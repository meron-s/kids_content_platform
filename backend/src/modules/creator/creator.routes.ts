import { Router } from "express";
import * as creatorController from "./creator.controller";
import * as verificationController from "./verification.controller";
import * as ledgerController from "./ledger.controller";
import * as payoutController from "./payout.controller";
import {
  authenticate,
  requireRoles,
  optionalAuthenticate,
  optionalChildProfile,
} from "../../middlewares/auth.middleware";
import { validate } from "../../middlewares/validate.middleware";
import {
  initiateUploadSchema,
  completeUploadSchema,
  createVideoSchema,
  updateVideoSchema,
  videoIdParamSchema,
  listCreatorVideosQuerySchema,
  updateCreatorProfileSchema,
} from "./creator.schema";

const router = Router();

// Public Creator Channel Route (for parents & children exploring channels)
router.get(
  "/channel/:id",
  optionalAuthenticate,
  optionalChildProfile,
  creatorController.getPublicChannel,
);

router.use(authenticate, requireRoles("CREATOR", "ADMIN", "SUPER_ADMIN"));

// Profile & Channel Assets
router.get("/profile", creatorController.getProfile);
router.put(
  "/profile",
  validate(updateCreatorProfileSchema),
  creatorController.updateProfile,
);
router.post("/avatar", creatorController.uploadAvatar);
router.post("/banner", creatorController.uploadBanner);

// Creator Identity KYC & Verification
router.get("/verification", verificationController.getVerificationStatus);
router.post("/verification/documents", verificationController.uploadDocument);
router.delete("/verification/documents/:id", verificationController.deleteDocument);
router.post("/verification/submit", verificationController.submitVerification);

// Financial Ledger & Payouts
router.get("/ledger/balance", ledgerController.getBalanceHandler);
router.get("/ledger/history", ledgerController.getLedgerHistoryHandler);
router.post("/payouts/request", payoutController.requestPayoutHandler);
router.get("/payouts", payoutController.listCreatorPayoutsHandler);

// S3 Presigned Upload Lifecycle
router.post(
  "/uploads/initiate",
  validate(initiateUploadSchema),
  creatorController.initiateUpload,
);
router.post(
  "/uploads/thumbnail-init",
  creatorController.initiateThumbnailUpload,
);
router.post(
  "/uploads/complete",
  validate(completeUploadSchema),
  creatorController.completeUpload,
);

// Video Management
router.post(
  "/videos",
  validate(createVideoSchema),
  creatorController.createDraft,
);
router.get(
  "/videos",
  validate(listCreatorVideosQuerySchema),
  creatorController.getVideos,
);
router.get(
  "/videos/:id",
  validate(videoIdParamSchema),
  creatorController.getVideo,
);
router.put(
  "/videos/:id",
  validate(updateVideoSchema),
  creatorController.updateVideo,
);
router.post(
  "/videos/:id/submit",
  validate(videoIdParamSchema),
  creatorController.submitForReview,
);
router.delete(
  "/videos/:id",
  validate(videoIdParamSchema),
  creatorController.deleteVideo,
);

export const creatorRoutes = router;
