import { randomUUID } from "crypto";
import { prisma } from "../../config/database";
import { env } from "../../config/env";
import {
  NotFoundError,
  ForbiddenError,
  BadRequestError,
} from "../../errors/app-error";
import * as storageService from "../../services/storage.service";
import { transcodeQueue } from "../../config/queue";
import { logger } from "../../utils/logger";
import { VerifiedChildProfile } from "../../middlewares/auth.middleware";
import { isAgeEligible, buildPlaybackUrls } from "../video/video.service";
import { getCreatorMonetizationSummary } from "./monetization.service";
import {
  VideoStatus,
  VideoType,
  AgeBand,
  MonetizationType,
  CreatorStatus,
} from "@prisma/client";

function formatDuration(sec?: number | null): string {
  if (!sec || sec <= 0) return "02:49";
  const mins = Math.floor(sec / 60);
  const s = Math.floor(sec % 60);
  return `${mins.toString().padStart(2, "0")}:${s.toString().padStart(2, "0")}`;
}

function resolveThumbnailUrl(videoId: string, rawUrl?: string | null): string {
  if (
    rawUrl &&
    rawUrl.trim().length > 0 &&
    !rawUrl.includes("127.0.0.1:9000") &&
    !rawUrl.includes("localhost:9000") &&
    rawUrl.startsWith("http")
  ) {
    return rawUrl;
  }
  return `${env.APP_BASE_URL.replace(/\/$/, "")}/api/v1/videos/${videoId}/thumbnail`;
}

async function getCreatorByUserId(userId: string) {
  const creator = await prisma.creatorProfile.findUnique({
    where: { userId },
  });
  if (!creator) {
    throw new NotFoundError(
      "Creator profile not found. Please complete creator registration first.",
    );
  }
  return creator;
}

export async function getProfile(userId: string) {
  const creator = await getCreatorByUserId(userId);

  const user = await prisma.user.findUnique({
    where: { id: userId },
    select: { email: true, phone: true },
  });

  const [
    totalVideos,
    publishedVideos,
    pendingReviewVideos,
    draftVideos,
    totalViews,
    totalLikes,
    watchAgg,
    latestVideoRaw,
    topVideosRaw,
    watchHistoryEntries,
  ] = await Promise.all([
    prisma.video.count({ where: { creatorId: creator.id } }),
    prisma.video.count({
      where: { creatorId: creator.id, status: VideoStatus.PUBLISHED },
    }),
    prisma.video.count({
      where: { creatorId: creator.id, status: VideoStatus.PENDING_REVIEW },
    }),
    prisma.video.count({
      where: { creatorId: creator.id, status: VideoStatus.DRAFT },
    }),
    prisma.watchHistory.count({
      where: { video: { creatorId: creator.id } },
    }),
    prisma.favorite.count({
      where: { video: { creatorId: creator.id } },
    }),
    prisma.watchHistory.aggregate({
      where: { video: { creatorId: creator.id } },
      _sum: { progressSec: true, totalWatchSec: true },
    }),
    prisma.video.findFirst({
      where: { creatorId: creator.id },
      orderBy: { createdAt: "desc" },
      include: {
        _count: {
          select: { watchHistory: true, favorites: true },
        },
      },
    }),
    prisma.video.findMany({
      where: { creatorId: creator.id },
      take: 3,
      include: {
        _count: {
          select: { watchHistory: true, favorites: true },
        },
      },
      orderBy: {
        watchHistory: { _count: "desc" },
      },
    }),
    prisma.watchHistory.findMany({
      where: { video: { creatorId: creator.id } },
      select: {
        child: {
          select: { ageBand: true },
        },
        video: {
          select: { language: true },
        },
      },
      take: 200,
    }),
  ]);

  const sumTotalSec = watchAgg._sum.totalWatchSec || 0;
  const sumProgressSec = watchAgg._sum.progressSec || 0;
  const totalWatchSec = Math.max(sumTotalSec, sumProgressSec);
  const totalWatchMinutes = Math.round(totalWatchSec / 60);
  const totalWatchHours = Number((totalWatchSec / 3600).toFixed(2));
  const monetizationSummary = await getCreatorMonetizationSummary(creator.id);

  // Audience age distribution
  const ageDist: Record<string, number> = {
    TODDLER: 0,
    PRESCHOOL: 0,
    SCHOOL_AGE: 0,
    PRE_TEEN: 0,
  };
  const langDist: Record<string, number> = {
    am: 0,
    om: 0,
    ti: 0,
    en: 0,
  };

  for (const entry of watchHistoryEntries) {
    if (entry.child?.ageBand && ageDist[entry.child.ageBand] !== undefined) {
      ageDist[entry.child.ageBand]++;
    }
    if (entry.video?.language && langDist[entry.video.language] !== undefined) {
      langDist[entry.video.language]++;
    }
  }

  const latestVideo = latestVideoRaw
    ? {
        id: latestVideoRaw.id,
        title: latestVideoRaw.title,
        thumbnailUrl: resolveThumbnailUrl(
          latestVideoRaw.id,
          latestVideoRaw.thumbnailUrl,
        ),
        status: latestVideoRaw.status,
        durationSec: latestVideoRaw.durationSec,
        createdAt: latestVideoRaw.createdAt,
        views: latestVideoRaw._count.watchHistory,
        likes: latestVideoRaw._count.favorites,
      }
    : null;

  const topVideos = topVideosRaw.map((v) => ({
    id: v.id,
    title: v.title,
    thumbnailUrl: resolveThumbnailUrl(v.id, v.thumbnailUrl),
    status: v.status,
    durationSec: v.durationSec,
    createdAt: v.createdAt,
    views: v._count.watchHistory,
    likes: v._count.favorites,
  }));

  return {
    ...creator,
    email: user?.email ?? null,
    phone: user?.phone ?? null,
    stats: {
      totalVideos,
      publishedVideos,
      pendingReviewVideos,
      draftVideos,
      totalViews,
      totalLikes,
      totalWatchSec,
      totalWatchMinutes,
      totalWatchHours,
      watchHoursAboveThreshold: monetizationSummary.watchHoursAboveThreshold,
      currentBalance: monetizationSummary.currentBalance,
      totalEarnedEtb: monetizationSummary.totalEarnedEtb,
      totalPaidEtb: monetizationSummary.totalPaidEtb,
      pendingPayoutsEtb: monetizationSummary.pendingPayoutsEtb,
      payoutsCount: monetizationSummary.payoutsCount,
      lastPaidAt: monetizationSummary.lastPaidAt,
      monetization: {
        isMonetized: monetizationSummary.isMonetized,
        isKycVerified: monetizationSummary.isKycVerified,
        meetsWatchHours: monetizationSummary.meetsWatchHours,
        currentWatchHours: monetizationSummary.totalWatchHours,
        watchHoursAboveThreshold: monetizationSummary.watchHoursAboveThreshold,
        minWatchHours: monetizationSummary.minWatchHoursRequired,
        progressPercent: monetizationSummary.watchHoursProgressPercent,
      },
      latestVideo,
      topVideos,
      audienceDemographics: {
        ageBands: ageDist,
        languages: langDist,
        sampleSize: watchHistoryEntries.length,
      },
    },
  };
}

export async function updateProfile(
  userId: string,
  data: {
    displayName?: string;
    bio?: string;
    avatarUrl?: string;
    bannerUrl?: string;
    country?: string;
    paymentPref?: string;
    paymentAccount?: string;
    paymentPhone?: string;
    paymentName?: string;
    telebirrAccountName?: string;
    cbeAccountName?: string;
  },
) {
  const creator = await getCreatorByUserId(userId);
  const nextPref = data.paymentPref
    ? data.paymentPref === "CBE" || data.paymentPref === "CBE_BIRR"
      ? "CBE_BIRR"
      : "TELEBIRR"
    : creator.paymentPref;
  const nextTelebirrName =
    data.telebirrAccountName !== undefined
      ? data.telebirrAccountName.trim() || null
      : creator.telebirrAccountName;
  const nextCbeName =
    data.cbeAccountName !== undefined
      ? data.cbeAccountName.trim() || null
      : creator.cbeAccountName;
  const derivedPaymentName =
    data.paymentName !== undefined
      ? data.paymentName.trim() || null
      : nextPref === "CBE_BIRR"
        ? nextCbeName || creator.paymentName || nextTelebirrName
        : nextTelebirrName || creator.paymentName || nextCbeName;

  const normalizedData = {
    ...data,
    ...(data.paymentPref ? { paymentPref: nextPref ?? "TELEBIRR" } : {}),
    ...(data.telebirrAccountName !== undefined
      ? { telebirrAccountName: nextTelebirrName }
      : {}),
    ...(data.cbeAccountName !== undefined
      ? { cbeAccountName: nextCbeName }
      : {}),
    ...(derivedPaymentName !== undefined
      ? { paymentName: derivedPaymentName }
      : {}),
  };
  return prisma.creatorProfile.update({
    where: { id: creator.id },
    data: normalizedData,
  });
}

/**
 * Uploads channel avatar (logo) or banner directly to Docker MinIO S3 object storage.
 */
export async function uploadCreatorMedia(
  userId: string,
  type: "avatar" | "banner",
  data: { mediaData: string; contentType?: string },
) {
  const creator = await getCreatorByUserId(userId);

  let finalUrl: string;
  if (
    data.mediaData.startsWith("http://") ||
    data.mediaData.startsWith("https://")
  ) {
    finalUrl = data.mediaData;
  } else {
    let base64Content = data.mediaData;
    let extension = "jpg";
    let mimeType = data.contentType || "image/jpeg";

    const matches = data.mediaData.match(
      /^data:image\/([a-zA-Z0-9+.-]+);base64,(.+)$/,
    );
    if (matches) {
      extension = matches[1].toLowerCase().replace("jpeg", "jpg");
      base64Content = matches[2];
      mimeType = `image/${extension === "jpg" ? "jpeg" : extension}`;
    }

    const buffer = Buffer.from(base64Content, "base64");
    if (buffer.length === 0) {
      throw new BadRequestError("Invalid image data provided");
    }

    const folder = type === "avatar" ? "avatars" : "banners";
    const storageKey = `${folder}/creator_${creator.id}_${Date.now()}.${extension}`;
    finalUrl = await storageService.uploadBuffer(storageKey, buffer, mimeType);
  }

  const updated = await prisma.creatorProfile.update({
    where: { id: creator.id },
    data: type === "avatar" ? { avatarUrl: finalUrl } : { bannerUrl: finalUrl },
  });

  return {
    url: finalUrl,
    creator: updated,
    message: `${type === "avatar" ? "Channel logo" : "Channel banner"} updated successfully`,
  };
}

export async function initiateUpload(
  userId: string,
  data: {
    videoId?: string;
    contentType?: string;
    title?: string;
    description?: string;
    categoryId?: string;
    videoType?: "SHORT_FORM" | "LONG_FORM";
    ageBand?: "TODDLER" | "PRESCHOOL" | "SCHOOL_AGE" | "PRE_TEEN";
    language?: string;
    tags?: string[];
    thumbnailUrl?: string;
    durationSec?: number;
  },
) {
  const creator = await getCreatorByUserId(userId);

  // Fallback to default category if none provided so videos are never orphaned from feeds
  let categoryId = data.categoryId;
  if (!categoryId) {
    const defaultCat = await prisma.category.findFirst({
      orderBy: { displayOrder: "asc" },
    });
    if (defaultCat) categoryId = defaultCat.id;
  }

  let video;
  const sanitizedThumbnail =
    data.thumbnailUrl && data.thumbnailUrl.trim()
      ? data.thumbnailUrl.trim()
      : null;

  if (data.videoId) {
    video = await prisma.video.findUnique({
      where: { id: data.videoId },
    });
    if (!video) throw new NotFoundError("Video not found");
    if (video.creatorId !== creator.id) {
      throw new ForbiddenError("You do not own this video");
    }
  } else {
    video = await prisma.video.create({
      data: {
        creatorId: creator.id,
        categoryId: categoryId || undefined,
        title: data.title || "Untitled Video Draft",
        description: data.description,
        videoType: data.videoType || VideoType.LONG_FORM,
        ageBand: (data.ageBand as AgeBand) || AgeBand.PRESCHOOL,
        language: data.language || "am",
        tags: data.tags || [],
        thumbnailUrl: sanitizedThumbnail,
        durationSec: data.durationSec || 169,
        status: VideoStatus.UPLOADING,
      },
    });
  }

  const presigned = await storageService.generatePresignedVideoUploadUrl(
    creator.id,
    video.id,
    data.contentType || "video/mp4",
  );

  await prisma.video.update({
    where: { id: video.id },
    data: {
      status: VideoStatus.UPLOADING,
      originalStorageKey: presigned.storageKey,
      ...(categoryId ? { categoryId } : {}),
      ...(data.title ? { title: data.title } : {}),
      ...(data.description !== undefined ? { description: data.description } : {}),
      ...(data.ageBand ? { ageBand: data.ageBand as AgeBand } : {}),
      ...(data.language ? { language: data.language } : {}),
      ...(data.tags ? { tags: data.tags } : {}),
      durationSec: data.durationSec || video.durationSec || 169,
      thumbnailUrl: sanitizedThumbnail,
    },
  });

  return {
    videoId: video.id,
    ...presigned,
  };
}

export async function completeUpload(userId: string, videoId: string) {
  const creator = await getCreatorByUserId(userId);

  const video = await prisma.video.findUnique({
    where: { id: videoId },
  });
  if (!video) throw new NotFoundError("Video not found");
  if (video.creatorId !== creator.id) {
    throw new ForbiddenError("You do not own this video");
  }

  if (!video.originalStorageKey) {
    throw new BadRequestError(
      "Upload session was not initiated for this video",
    );
  }

  const exists = await storageService.checkObjectExists(
    video.originalStorageKey,
  );
  if (!exists) {
    throw new BadRequestError(
      "Binary file not found in storage. Ensure direct S3 upload completed successfully.",
    );
  }

  const updatedVideo = await prisma.$transaction(async (tx) => {
    const v = await tx.video.update({
      where: { id: video.id },
      data: {
        status: VideoStatus.UPLOADED,
      },
    });

    const job = await tx.videoProcessingJob.create({
      data: {
        videoId: video.id,
        status: "PENDING",
      },
    });

    return { video: v, job };
  });

  // Enqueue asynchronous multi-bitrate HLS transcoding in BullMQ
  try {
    await transcodeQueue.add(
      "transcode",
      {
        videoId: video.id,
        storageKey: video.originalStorageKey,
        creatorId: creator.id,
        jobId: updatedVideo.job.id,
      },
      {
        attempts: 3,
        backoff: {
          type: "exponential",
          delay: 5000,
        },
      },
    );
    logger.info(
      `[Creator Upload] Enqueued transcode job #${updatedVideo.job.id} for video ${video.id}`,
    );
  } catch (queueErr) {
    logger.warn(
      `[Creator Upload] Failed to enqueue BullMQ transcode job: ${queueErr}`,
    );
  }

  return {
    message: "Upload completed successfully. Video is queued for processing.",
    video: updatedVideo.video,
    processingJobId: updatedVideo.job.id,
  };
}

export async function createVideoDraft(
  userId: string,
  data: {
    title: string;
    description?: string;
    categoryId?: string;
    videoType?: "SHORT_FORM" | "LONG_FORM";
    ageBand?: "TODDLER" | "PRESCHOOL" | "SCHOOL_AGE" | "PRE_TEEN";
    language?: string;
    tags?: string[];
    monetization?: "FREE" | "PREMIUM" | "AD_SUPPORTED";
    thumbnailUrl?: string;
  },
) {
  const creator = await getCreatorByUserId(userId);

  return prisma.video.create({
    data: {
      creatorId: creator.id,
      title: data.title,
      description: data.description,
      categoryId: data.categoryId,
      videoType: data.videoType || VideoType.LONG_FORM,
      ageBand: (data.ageBand as AgeBand) || AgeBand.PRESCHOOL,
      language: data.language || "am",
      tags: data.tags || [],
      monetization:
        (data.monetization as MonetizationType) || MonetizationType.FREE,
      thumbnailUrl: data.thumbnailUrl,
      status: VideoStatus.DRAFT,
    },
    include: {
      category: {
        select: { id: true, name: true, slug: true },
      },
    },
  });
}

export async function getVideos(
  userId: string,
  query: { status?: VideoStatus; page: number; limit: number },
) {
  const creator = await getCreatorByUserId(userId);
  const skip = (query.page - 1) * query.limit;

  const where = {
    creatorId: creator.id,
    ...(query.status ? { status: query.status } : {}),
  };

  const [total, videos] = await Promise.all([
    prisma.video.count({ where }),
    prisma.video.findMany({
      where,
      skip,
      take: query.limit,
      orderBy: { createdAt: "desc" },
      include: {
        category: {
          select: { id: true, name: true, slug: true },
        },
        assets: {
          select: { id: true, type: true, resolution: true },
        },
        _count: {
          select: {
            watchHistory: true,
            favorites: true,
          },
        },
      },
    }),
  ]);

  const formattedVideos = videos.map((v) => ({
    ...v,
    thumbnailUrl: resolveThumbnailUrl(v.id, v.thumbnailUrl),
    viewsCount: v._count?.watchHistory || 0,
    likesCount: v._count?.favorites || 0,
    durationSeconds: v.durationSec || 0,
  }));

  return {
    data: formattedVideos,
    meta: {
      total,
      page: query.page,
      limit: query.limit,
      totalPages: Math.ceil(total / query.limit),
    },
  };
}

/**
 * Public Creator Channel Profile for parents and kids (YouTube-style channel page).
 */
export async function getPublicChannelDetails(
  creatorId: string,
  childProfile?: VerifiedChildProfile,
) {
  const cleanedId = creatorId ? decodeURIComponent(creatorId).trim() : "";
  const creator = await prisma.creatorProfile.findFirst({
    where: {
      OR: [
        { id: cleanedId },
        { userId: cleanedId },
      ],
    },
    select: {
      id: true,
      userId: true,
      displayName: true,
      bio: true,
      country: true,
      status: true,
      avatarUrl: true,
      bannerUrl: true,
      createdAt: true,
    },
  });

  if (!creator) {
    throw new NotFoundError("Creator channel not found");
  }

  // Get all published videos by this creator
  const videos = await prisma.video.findMany({
    where: {
      OR: [
        { creatorId: creator.id },
        { creator: { userId: creator.userId } },
      ],
      status: VideoStatus.PUBLISHED,
    },
    orderBy: [{ publishedAt: "desc" }, { createdAt: "desc" }],
    include: {
      category: { select: { id: true, name: true, slug: true } },
      _count: { select: { favorites: true, watchHistory: true } },
    },
  });

  let totalViews = 0;
  let totalLikes = 0;
  for (const v of videos) {
    totalViews += v._count.watchHistory;
    totalLikes += v._count.favorites;
  }

  const watchAgg = await prisma.watchHistory.aggregate({
    where: {
      video: {
        OR: [
          { creatorId: creator.id },
          { creator: { userId: creator.userId } },
        ],
      },
    },
    _sum: { totalWatchSec: true, progressSec: true },
  });
  const totalWatchSec = Math.max(
    watchAgg._sum.totalWatchSec || 0,
    watchAgg._sum.progressSec || 0,
  );
  const totalWatchHours = Number((totalWatchSec / 3600).toFixed(1));

  // Enforce COPPA age filtering if viewing as a child
  const eligibleVideos = childProfile
    ? videos.filter((v) => isAgeEligible(childProfile.ageBand, v.ageBand))
    : videos;

  const resolvedAvatarUrl = creator.avatarUrl
    ? creator.avatarUrl
        .replaceAll("127.0.0.1:9000", "localhost:4000")
        .replaceAll("localhost:9000", "localhost:4000")
    : null;
  const resolvedBannerUrl = creator.bannerUrl
    ? creator.bannerUrl
        .replaceAll("127.0.0.1:9000", "localhost:4000")
        .replaceAll("localhost:9000", "localhost:4000")
    : null;

  const formattedVideos = eligibleVideos.map((v) => ({
    id: v.id,
    title: v.title,
    description: v.description,
    videoType: v.videoType,
    ageBand: v.ageBand,
    language: v.language,
    tags: v.tags,
    thumbnailUrl: buildPlaybackUrls(v).thumbnailUrl,
    durationSec: v.durationSec || 169,
    duration: formatDuration(v.durationSec || 169),
    views: `${v._count.watchHistory} views`,
    likes: v._count.favorites,
    creatorId: creator.id,
    creator: {
      id: creator.id,
      displayName: creator.displayName,
      avatarUrl: resolvedAvatarUrl,
      status: creator.status,
      isVerified:
        creator.status !== CreatorStatus.REJECTED &&
        creator.status !== CreatorStatus.SUSPENDED,
    },
    channelName: creator.displayName,
    channelVerified:
      creator.status !== CreatorStatus.REJECTED &&
      creator.status !== CreatorStatus.SUSPENDED,
    channelAvatar:
      resolvedAvatarUrl ||
      "https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200",
    category: v.category?.name || "General",
    playbackUrl: buildPlaybackUrls(v).playbackUrl,
    streamUrl: buildPlaybackUrls(v).streamUrl,
    publishedAt: v.publishedAt || v.createdAt,
  }));

  const channelData = {
    ...creator,
    isVerified:
      creator.status !== CreatorStatus.REJECTED &&
      creator.status !== CreatorStatus.SUSPENDED,
    avatarUrl: resolvedAvatarUrl,
    bannerUrl: resolvedBannerUrl,
    totalVideos: videos.length,
    totalViews,
    totalLikes,
    totalWatchHours,
    stats: {
      totalVideos: videos.length,
      totalViews,
      totalLikes,
      totalWatchHours,
    },
  };

  return {
    channel: channelData,
    creator: channelData,
    videos: formattedVideos,
  };
}

export async function getVideoById(userId: string, videoId: string) {
  const creator = await getCreatorByUserId(userId);

  const video = await prisma.video.findUnique({
    where: { id: videoId },
    include: {
      category: true,
      assets: true,
      _count: {
        select: { watchHistory: true, favorites: true },
      },
      processingJobs: {
        orderBy: { createdAt: "desc" },
        take: 5,
      },
    },
  });

  if (!video) throw new NotFoundError("Video not found");
  if (video.creatorId !== creator.id) {
    throw new ForbiddenError("You do not have access to this video");
  }

  const watchAgg = await prisma.watchHistory.aggregate({
    where: { videoId },
    _sum: { progressSec: true, totalWatchSec: true },
  });

  const totalWatchSec = Math.max(
    watchAgg._sum.totalWatchSec || 0,
    watchAgg._sum.progressSec || 0,
  );

  return {
    ...video,
    viewsCount: video._count.watchHistory,
    likesCount: video._count.favorites,
    totalWatchSec,
    totalWatchMinutes: Math.round(totalWatchSec / 60),
    totalWatchHours: Number((totalWatchSec / 3600).toFixed(1)),
    estimatedEarningsEtb: Number(
      ((totalWatchSec / 60) * 0.45 + video._count.watchHistory * 0.03).toFixed(2),
    ),
  };
}

export async function updateVideo(
  userId: string,
  videoId: string,
  data: Partial<{
    title: string;
    description: string;
    categoryId: string | null;
    videoType: VideoType;
    ageBand: AgeBand;
    language: string;
    tags: string[];
    monetization: MonetizationType;
    thumbnailUrl: string | null;
  }>,
) {
  const creator = await getCreatorByUserId(userId);
  const video = await prisma.video.findUnique({ where: { id: videoId } });

  if (!video) throw new NotFoundError("Video not found");
  if (video.creatorId !== creator.id) {
    throw new ForbiddenError("You do not have permission to edit this video");
  }

  if (
    video.status === VideoStatus.PENDING_REVIEW ||
    video.status === VideoStatus.UNDER_REVIEW
  ) {
    throw new BadRequestError(
      "Cannot edit video while it is currently under review by moderators",
    );
  }

  const sanitizedData = { ...data };
  if (data.thumbnailUrl !== undefined) {
    sanitizedData.thumbnailUrl =
      data.thumbnailUrl && data.thumbnailUrl.trim()
        ? data.thumbnailUrl.trim()
        : null;
  }

  return prisma.video.update({
    where: { id: videoId },
    data: sanitizedData,
    include: {
      category: true,
    },
  });
}

export async function submitForReview(userId: string, videoId: string) {
  const creator = await getCreatorByUserId(userId);

  /* National ID / manual creator approval gate commented out
  if (creator.status !== CreatorStatus.APPROVED) {
    throw new ForbiddenError(
      "Creator identity verification required before submitting videos for publishing. Please complete identity KYC in Creator Studio.",
      { reason: "CREATOR_NOT_VERIFIED", creatorStatus: creator.status }
    );
  }
  */
  if (
    creator.status === CreatorStatus.REJECTED ||
    creator.status === CreatorStatus.SUSPENDED
  ) {
    throw new ForbiddenError(
      "Creator account is not permitted to submit videos.",
      { reason: "CREATOR_RESTRICTED", creatorStatus: creator.status },
    );
  }

  const video = await prisma.video.findUnique({ where: { id: videoId } });

  if (!video) throw new NotFoundError("Video not found");
  if (video.creatorId !== creator.id) {
    throw new ForbiddenError("You do not own this video");
  }

  if (!video.originalStorageKey) {
    throw new BadRequestError(
      "Cannot submit video for review without uploading a video file",
    );
  }

  if (video.status === VideoStatus.PENDING_REVIEW) {
    throw new BadRequestError("Video is already pending review");
  }

  // Videos must be reviewed and approved by an administrator before being published
  return prisma.video.update({
    where: { id: videoId },
    data: {
      status: VideoStatus.PENDING_REVIEW,
      rejectionReason: null,
    },
  });
}

export async function deleteVideo(userId: string, videoId: string) {
  const creator = await getCreatorByUserId(userId);
  const video = await prisma.video.findUnique({ where: { id: videoId } });

  if (!video) throw new NotFoundError("Video not found");
  if (video.creatorId !== creator.id) {
    throw new ForbiddenError("You do not own this video");
  }

  if (video.status === VideoStatus.PUBLISHED) {
    throw new BadRequestError(
      "Published videos cannot be deleted directly. Request removal from platform admin.",
    );
  }

  if (video.originalStorageKey) {
    await storageService.deleteObject(video.originalStorageKey);
  }

  await prisma.video.delete({ where: { id: videoId } });

  return { message: "Video deleted successfully" };
}

export async function initiateThumbnailUpload(
  userId: string,
  contentType: string = "image/jpeg",
) {
  const creator = await getCreatorByUserId(userId);
  const assetId = randomUUID();
  const presigned = await storageService.generatePresignedAssetUploadUrl(
    "thumbnails",
    creator.id,
    assetId,
    contentType,
  );
  const publicUrl = env.CDN_BASE_URL
    ? `${env.CDN_BASE_URL.replace(/\/$/, "")}/${presigned.storageKey}`
    : `${env.AWS_S3_ENDPOINT}/${env.AWS_S3_BUCKET}/${presigned.storageKey}`;

  return {
    ...presigned,
    publicUrl,
  };
}
