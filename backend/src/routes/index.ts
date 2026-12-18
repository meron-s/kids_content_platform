import { Router } from "express";
import { healthRoutes } from "../modules/health/health.routes";
import { mobileRoutes } from "./mobile.routes";
import { adminRoutes } from "./admin.routes";
import { authRoutes } from "../modules/auth/auth.routes";
import { parentRoutes } from "../modules/parent/parent.routes";
import { creatorRoutes } from "../modules/creator/creator.routes";
import { videoRoutes } from "../modules/video/video.routes";
import { subscriptionRoutes } from "../modules/subscription/subscription.routes";
import { paymentRoutes } from "../modules/payment/payment.routes";
import { notificationRoutes } from "../modules/notification/notification.routes";
import * as adminController from "../modules/admin/admin.controller";

const router = Router();

router.use("/health", healthRoutes);

// Public categories listing for mobile catalog and creators
router.get("/categories", adminController.getPublicCategoriesHandler);
router.get("/avatars", adminController.getPublicAvatarsHandler);

router.use("/mobile", mobileRoutes);
router.use("/admin", adminRoutes);

router.use("/auth", authRoutes);
router.use("/parent", parentRoutes);
router.use("/creator", creatorRoutes);
router.use("/videos", videoRoutes);
router.use("/subscriptions", subscriptionRoutes);
router.use("/payments", paymentRoutes);
router.use("/notifications", notificationRoutes);

export const apiV1Router = router;
