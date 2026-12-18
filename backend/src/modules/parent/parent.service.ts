import bcrypt from "bcryptjs";
import { prisma } from "../../config/database";
import { env } from "../../config/env";
import * as storageService from "../../services/storage.service";
import {
  NotFoundError,
  ForbiddenError,
  BadRequestError,
  UnauthorizedError,
} from "../../errors/app-error";

export async function verifyChildOwnership(userId: string, childId: string) {
  const child = await prisma.childProfile.findUnique({
    where: { id: childId },
    include: { parent: true },
  });

  if (!child) throw new NotFoundError("Child profile not found");
  if (child.parent.userId !== userId) {
    throw new ForbiddenError(
      "You do not have permission to manage this child profile",
    );
  }
  return child;
}

export async function getProfile(userId: string) {
  const profile = await prisma.parentProfile.findUnique({
    where: { userId },
    select: {
      id: true,
      userId: true,
      fullName: true,
      avatarUrl: true,
      preferredLang: true,
      createdAt: true,
      updatedAt: true,
      children: {
        where: { isActive: true },
        select: {
          id: true,
          nickname: true,
          avatarUrl: true,
          ageBand: true,
          birthDate: true,
          languagePref: true,
          dailyLimitMin: true,
          bedtimeStart: true,
          bedtimeEnd: true,
        },
      },
    },
  });
  if (!profile) throw new NotFoundError("Parent profile not found");
  return profile;
}

export async function updateProfile(
  userId: string,
  data: {
    fullName?: string;
    preferredLang?: string;
    parentPin?: string;
    avatarUrl?: string;
  },
) {
  const parent = await prisma.parentProfile.findUnique({ where: { userId } });
  if (!parent) throw new NotFoundError("Parent profile not found");

  const updateData: {
    fullName?: string;
    preferredLang?: string;
    parentPinHash?: string;
    avatarUrl?: string;
  } = {};
  if (data.fullName) updateData.fullName = data.fullName;
  if (data.preferredLang) updateData.preferredLang = data.preferredLang;
  if (data.avatarUrl !== undefined) updateData.avatarUrl = data.avatarUrl;
  if (data.parentPin) {
    updateData.parentPinHash = await bcrypt.hash(data.parentPin, 10);
  }

  return prisma.parentProfile.update({
    where: { userId },
    data: updateData,
    select: {
      id: true,
      userId: true,
      fullName: true,
      avatarUrl: true,
      preferredLang: true,
      createdAt: true,
      updatedAt: true,
    },
  });
}

export async function uploadAvatar(
  userId: string,
  data: { avatarData: string; contentType?: string; childId?: string },
) {
  const parent = await prisma.parentProfile.findUnique({ where: { userId } });
  if (!parent) throw new NotFoundError("Parent profile not found");

  let child: any = null;
  if (data.childId) {
    child = await verifyChildOwnership(userId, data.childId);
  }

  let finalAvatarUrl: string;

  if (
    data.avatarData.startsWith("http://") ||
    data.avatarData.startsWith("https://")
  ) {
    // Direct URL or preset avatar
    finalAvatarUrl = data.avatarData;
  } else {
    // Base64 image upload directly to MinIO S3 object storage (Docker)
    let base64Content = data.avatarData;
    let extension = "jpg";
    let mimeType = data.contentType || "image/jpeg";

    const matches = data.avatarData.match(
      /^data:image\/([a-zA-Z0-9+.-]+);base64,(.+)$/,
    );
    if (matches) {
      extension = matches[1].toLowerCase().replace("jpeg", "jpg");
      base64Content = matches[2];
      mimeType = `image/${extension === "jpg" ? "jpeg" : extension}`;
    } else if (data.contentType) {
      if (data.contentType.includes("png")) {
        extension = "png";
        mimeType = "image/png";
      } else if (data.contentType.includes("webp")) {
        extension = "webp";
        mimeType = "image/webp";
      }
    }

    const buffer = Buffer.from(base64Content, "base64");
    if (buffer.length === 0) {
      throw new BadRequestError("Invalid image data provided");
    }

    // Put object directly into Docker MinIO S3 storage (ethio-kids-media bucket)
    const storageKey = `avatars/avatar_${child ? `child_${child.id}` : `parent_${parent.id}`}_${Date.now()}.${extension}`;
    finalAvatarUrl = await storageService.uploadBuffer(storageKey, buffer, mimeType);
  }

  if (child) {
    await prisma.childProfile.update({
      where: { id: child.id },
      data: { avatarUrl: finalAvatarUrl },
    });
    return {
      avatarUrl: finalAvatarUrl,
      childId: child.id,
      message: "Child avatar updated successfully",
    };
  } else {
    await prisma.parentProfile.update({
      where: { userId },
      data: { avatarUrl: finalAvatarUrl },
    });
    return {
      avatarUrl: finalAvatarUrl,
      message: "Parent avatar updated successfully",
    };
  }
}

export async function listChildren(userId: string) {
  const parent = await prisma.parentProfile.findUnique({ where: { userId } });
  if (!parent) throw new NotFoundError("Parent profile not found");

  return prisma.childProfile.findMany({
    where: { parentId: parent.id, isActive: true },
    orderBy: { createdAt: "asc" },
  });
}

export async function createChild(
  userId: string,
  data: {
    nickname: string;
    avatarUrl?: string;
    ageBand: "TODDLER" | "PRESCHOOL" | "SCHOOL_AGE" | "PRE_TEEN";
    birthDate?: string;
    languagePref?: string;
    dailyLimitMin?: number | null;
    bedtimeStart?: string;
    bedtimeEnd?: string;
  },
) {
  const parent = await prisma.parentProfile.findUnique({ where: { userId } });
  if (!parent) throw new NotFoundError("Parent profile not found");

  return prisma.childProfile.create({
    data: {
      parentId: parent.id,
      nickname: data.nickname,
      avatarUrl: data.avatarUrl,
      ageBand: data.ageBand,
      birthDate: data.birthDate ? new Date(data.birthDate) : null,
      languagePref: data.languagePref || "am",
      dailyLimitMin: data.dailyLimitMin ?? null,
      bedtimeStart: data.bedtimeStart,
      bedtimeEnd: data.bedtimeEnd,
    },
  });
}

export async function updateChild(
  userId: string,
  childId: string,
  data: {
    nickname?: string;
    avatarUrl?: string;
    ageBand?: "TODDLER" | "PRESCHOOL" | "SCHOOL_AGE" | "PRE_TEEN";
    languagePref?: string;
    dailyLimitMin?: number | null;
    bedtimeStart?: string;
    bedtimeEnd?: string;
  },
) {
  await verifyChildOwnership(userId, childId);

  return prisma.childProfile.update({
    where: { id: childId },
    data: {
      ...data,
    },
  });
}

export async function deleteChild(userId: string, childId: string) {
  await verifyChildOwnership(userId, childId);

  return prisma.childProfile.update({
    where: { id: childId },
    data: { isActive: false },
  });
}

export async function setPin(userId: string, pin: string) {
  const parent = await prisma.parentProfile.findUnique({
    where: { userId },
  });

  if (!parent) throw new NotFoundError("Parent profile not found");
  if (parent.parentPinHash) {
    throw new BadRequestError(
      "Parent PIN is already configured. Use the change PIN endpoint to update it.",
    );
  }

  const parentPinHash = await bcrypt.hash(pin, 10);
  await prisma.parentProfile.update({
    where: { userId },
    data: { parentPinHash },
  });

  return { message: "Parent PIN configured successfully" };
}

export async function changePin(
  userId: string,
  currentPin: string,
  newPin: string,
) {
  const parent = await prisma.parentProfile.findUnique({
    where: { userId },
  });

  if (!parent) throw new NotFoundError("Parent profile not found");
  if (!parent.parentPinHash) {
    throw new BadRequestError(
      "Parent PIN is not configured on this account. Please set a PIN first.",
    );
  }

  const isCurrentPinValid = await bcrypt.compare(
    currentPin,
    parent.parentPinHash,
  );
  if (!isCurrentPinValid) {
    throw new UnauthorizedError("Current Parent PIN is incorrect");
  }

  const parentPinHash = await bcrypt.hash(newPin, 10);
  await prisma.parentProfile.update({
    where: { userId },
    data: { parentPinHash },
  });

  return { message: "Parent PIN updated successfully" };
}

export async function resetPinWithPassword(
  userId: string,
  password: string,
  newPin: string,
) {
  const user = await prisma.user.findUnique({
    where: { id: userId },
    include: { parentProfile: true },
  });

  if (!user || !user.parentProfile) {
    throw new NotFoundError("Parent account not found");
  }

  const isPasswordValid = await bcrypt.compare(password, user.passwordHash);
  if (!isPasswordValid) {
    throw new UnauthorizedError("Invalid account password");
  }

  const parentPinHash = await bcrypt.hash(newPin, 10);
  await prisma.parentProfile.update({
    where: { userId },
    data: { parentPinHash },
  });

  return { message: "Parent PIN has been reset successfully" };
}

export async function getChildHistory(userId: string, childId: string) {
  await verifyChildOwnership(userId, childId);

  const history = await prisma.watchHistory.findMany({
    where: { childId },
    orderBy: { lastWatchedAt: "desc" },
    take: 50,
    include: {
      video: {
        include: {
          creator: { select: { displayName: true } },
          category: { select: { name: true } },
        },
      },
    },
  });

  return history.map((h) => ({
    id: h.id,
    videoId: h.videoId,
    title: h.video.title,
    thumbnailUrl: h.video.thumbnailUrl || `${env.APP_BASE_URL.replace(/\/$/, "")}/api/v1/videos/${h.videoId}/thumbnail`,
    durationSec: h.durationSec,
    progressSec: h.progressSec,
    completed: h.completed,
    lastWatchedAt: h.lastWatchedAt,
    channelName: h.video.creator?.displayName || "Ethio Kids",
    category: h.video.category?.name || "አኒሜሽን",
  }));
}


