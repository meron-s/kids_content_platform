import { Router } from "express";
import { authRoutes } from "../modules/auth/auth.routes";
import { parentRoutes } from "../modules/parent/parent.routes";
import { videoRoutes } from "../modules/video/video.routes";
import { creatorRoutes } from "../modules/creator/creator.routes";

const router = Router();

router.use("/auth", authRoutes);
router.use("/parent", parentRoutes);
router.use("/videos", videoRoutes);
router.use("/creator", creatorRoutes);

export const mobileRoutes = router;
