import { Request, Response, NextFunction } from "express";
import * as notificationService from "./notification.service";
import { formatSuccessResponse } from "../../utils/response";

export async function listNotificationsHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const limit = Math.min(Number(req.query.limit) || 30, 100);
    const data = await notificationService.listUserNotifications(req.user!.id, limit);
    res.status(200).json(formatSuccessResponse(data, "Notifications retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function getUnreadCountHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const data = await notificationService.getUnreadNotificationCount(req.user!.id);
    res.status(200).json(formatSuccessResponse(data, "Unread notification count retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function markNotificationReadHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const id = req.params.id as string;
    const data = await notificationService.markNotificationRead(req.user!.id, id);
    res.status(200).json(formatSuccessResponse(data, "Notification marked as read"));
  } catch (error) {
    next(error);
  }
}

export async function markAllNotificationsReadHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const data = await notificationService.markAllNotificationsRead(req.user!.id);
    res.status(200).json(formatSuccessResponse(data, "All notifications marked as read"));
  } catch (error) {
    next(error);
  }
}
