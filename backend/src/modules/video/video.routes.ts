import { Router } from "express";
import * as videoController from "./video.controller";
import {
  authenticate,
  optionalAuthenticate,
  optionalChildProfile,
} from "../../middlewares/auth.middleware";
import { validate } from "../../middlewares/validate.middleware";
import { z } from "zod";

const router = Router();

const videoIdParamSchema = z.object({
  params: z.object({
    id: z.string().uuid("Valid video UUID is required"),
  }),
});

const reportVideoSchema = z.object({
  params: z.object({
    id: z.string().uuid("Valid video UUID is required"),
  }),
  body: z.object({
    reason: z.string().min(1, "Reason is required"),
    details: z.string().optional(),
  }),
});

// 1. Public list of published videos (for mobile kids feed and exploration)
router.get(
  "/",
  optionalAuthenticate,
  optionalChildProfile,
  videoController.listVideos,
);

// 2. Short-form vertical swipe video feed (Spec Section 4.5 & 13.3)
router.get(
  "/shorts",
  optionalAuthenticate,
  optionalChildProfile,
  videoController.listShorts,
);

// 3. Saved favorites list for active child profile
router.get(
  "/favorites",
  optionalAuthenticate,
  optionalChildProfile,
  videoController.listFavorites,
);

// 3.1 YouTube-style video and channel search (Spec Section 4.1 & 13.3)
router.get(
  "/search",
  optionalAuthenticate,
  optionalChildProfile,
  videoController.searchVideos,
);

// 4. Direct video stream endpoint (supports HTTP 206 Range requests for HTML5 player & mobile)
router.get(
  "/:id/stream",
  videoController.streamVideo,
);

// 4.1 Adaptive HLS Master Playlist & Segment streaming endpoint
router.get(
  "/:id/hls/*",
  videoController.streamHlsAsset,
);

// 5. Direct thumbnail endpoint (pipes from S3 or falls back smoothly)
router.get(
  "/:id/thumbnail",
  videoController.getThumbnail,
);

// 6. Request signed HLS playback token/URL
router.post(
  "/:id/playback",
  validate(videoIdParamSchema),
  optionalAuthenticate,
  optionalChildProfile,
  videoController.requestPlayback,
);

// 7. Toggle or add favorite / like (Spec Section 4.1 & 13.3, YouTube style)
router.post(
  "/:id/favorite",
  validate(videoIdParamSchema),
  optionalAuthenticate,
  optionalChildProfile,
  videoController.toggleFavorite,
);
router.post(
  "/:id/like",
  validate(videoIdParamSchema),
  optionalAuthenticate,
  optionalChildProfile,
  videoController.toggleFavorite,
);

// 8. Delete favorite / like
router.delete(
  "/:id/favorite",
  validate(videoIdParamSchema),
  optionalAuthenticate,
  optionalChildProfile,
  videoController.removeFavorite,
);
router.delete(
  "/:id/like",
  validate(videoIdParamSchema),
  optionalAuthenticate,
  optionalChildProfile,
  videoController.removeFavorite,
);

// 9. Update & fetch resume progress & watch history (Spec Section 4.1 & 13.3)
router.get(
  "/:id/progress",
  validate(videoIdParamSchema),
  optionalAuthenticate,
  optionalChildProfile,
  videoController.getProgress,
);
router.post(
  "/:id/progress",
  validate(videoIdParamSchema),
  optionalAuthenticate,
  optionalChildProfile,
  videoController.updateProgress,
);

// 10. Report video for child safety moderation
router.post(
  "/:id/report",
  validate(reportVideoSchema),
  optionalAuthenticate,
  optionalChildProfile,
  videoController.reportVideo,
);

// 11. Get video details with creator profile
router.get(
  "/:id",
  validate(videoIdParamSchema),
  optionalAuthenticate,
  optionalChildProfile,
  videoController.getVideoDetails,
);

export const videoRoutes = router;
