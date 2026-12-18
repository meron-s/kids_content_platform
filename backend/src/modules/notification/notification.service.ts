import { prisma } from "../../config/database";

export interface NotifyPayload {
  title: string;
  message: string;
  type?: string;
  entityType?: string;
  entityId?: string;
}

export async function notifyUser(userId: string, payload: NotifyPayload) {
  try {
    return await prisma.notification.create({
      data: {
        userId,
        title: payload.title,
        message: payload.message,
        type: payload.type || "INFO",
        entityType: payload.entityType || null,
        entityId: payload.entityId || null,
      },
    });
  } catch (err) {
    console.error("Failed to create user notification:", err);
    return null;
  }
}

export async function notifyAdmins(payload: NotifyPayload) {
  try {
    const admins = await prisma.user.findMany({
      where: {
        role: { in: ["ADMIN", "MODERATOR"] },
        status: "ACTIVE",
      },
      select: { id: true },
    });

    if (admins.length === 0) return [];

    await prisma.notification.createMany({
      data: admins.map((admin) => ({
        userId: admin.id,
        title: payload.title,
        message: payload.message,
        type: payload.type || "INFO",
        entityType: payload.entityType || null,
        entityId: payload.entityId || null,
      })),
    });
    return admins;
  } catch (err) {
    console.error("Failed to notify admins:", err);
    return [];
  }
}

export async function listUserNotifications(userId: string, limit = 30) {
  const [items, unreadCount] = await Promise.all([
    prisma.notification.findMany({
      where: { userId },
      orderBy: { createdAt: "desc" },
      take: limit,
    }),
    prisma.notification.count({
      where: { userId, isRead: false },
    }),
  ]);

  return { items, unreadCount };
}

export async function getUnreadNotificationCount(userId: string) {
  const unreadCount = await prisma.notification.count({
    where: { userId, isRead: false },
  });
  return { unreadCount };
}

export async function markNotificationRead(userId: string, notificationId: string) {
  await prisma.notification.updateMany({
    where: { id: notificationId, userId },
    data: { isRead: true },
  });
  return { success: true };
}

export async function markAllNotificationsRead(userId: string) {
  await prisma.notification.updateMany({
    where: { userId, isRead: false },
    data: { isRead: true },
  });
  return { success: true };
}
