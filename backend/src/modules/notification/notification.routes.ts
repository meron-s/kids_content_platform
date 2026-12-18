import { Router } from "express";
import { authenticate } from "../../middlewares/auth.middleware";
import * as notificationController from "./notification.controller";

const router = Router();

router.use(authenticate);

router.get("/", notificationController.listNotificationsHandler);
router.get("/unread-count", notificationController.getUnreadCountHandler);
router.post("/read-all", notificationController.markAllNotificationsReadHandler);
router.post("/:id/read", notificationController.markNotificationReadHandler);

export const notificationRoutes = router;
