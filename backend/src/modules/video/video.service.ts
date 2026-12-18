import { Request, Response } from "express";
import path from "path";
import { prisma } from "../../config/database";
import { env } from "../../config/env";
import {
  NotFoundError,
  ForbiddenError,
  BadRequestError,
} from "../../errors/app-error";
import * as storageService from "../../services/storage.service";
import {
  VerifiedChildProfile,
  AuthenticatedUser,
} from "../../middlewares/auth.middleware";
import { VideoStatus, VideoType, AgeBand, ReportStatus, CreatorStatus, VideoAssetType, MonetizationType } from "@prisma/client";
import { logger } from "../../utils/logger";
import {
  evaluateChildPlaybackAccess,
  recordWatchProgressDelta,
} from "../parent/parental-control.service";
import { hasActiveSubscription } from "../subscription/subscription.service";

const AGE_BAND_RANKS: Record<string, number> = {
  TODDLER: 1,
  PRESCHOOL: 2,
  SCHOOL_AGE: 3,
  EARLY_CHILDHOOD: 2,
  EARLY_ELEMENTARY: 3,
  LATE_ELEMENTARY: 4,
  PRE_TEEN: 4,
  ALL: 1,
};

export function isAgeEligible(
  childAgeBand?: string | null,
  videoAgeBand?: string | null,
): boolean {
  if (!videoAgeBand || videoAgeBand === "ALL") return true;
  if (!childAgeBand) return true;
  const childRank = AGE_BAND_RANKS[childAgeBand.toUpperCase()] ?? 2;
  const videoRank = AGE_BAND_RANKS[videoAgeBand.toUpperCase()] ?? 2;
  return childRank >= videoRank;
}

export function getAllowedAgeBandsForChild(childAgeBand?: string | null): AgeBand[] {
  if (!childAgeBand) {
    return [AgeBand.TODDLER, AgeBand.PRESCHOOL, AgeBand.SCHOOL_AGE, AgeBand.PRE_TEEN];
  }
  const rank = AGE_BAND_RANKS[childAgeBand.toUpperCase()] ?? 2;
  const allowed: AgeBand[] = [];
  if (rank >= 1) allowed.push(AgeBand.TODDLER);
  if (rank >= 2) allowed.push(AgeBand.PRESCHOOL);
  if (rank >= 3) allowed.push(AgeBand.SCHOOL_AGE);
  if (rank >= 4) allowed.push(AgeBand.PRE_TEEN);
  return allowed;
}

function formatDuration(sec?: number | null): string {
  if (!sec || sec <= 0) return "02:49";
  const mins = Math.floor(sec / 60);
  const s = Math.floor(sec % 60);
  return `${mins.toString().padStart(2, "0")}:${s.toString().padStart(2, "0")}`;
}

export function buildPlaybackUrls(v: {
  id: string;
  originalStorageKey?: string | null;
  hlsMasterKey?: string | null;
  thumbnailUrl?: string | null;
}) {
  const cdnBase = (
    env.CDN_BASE_URL ||
    "https://pub-869d259e83de464188abb755e4c8eeef.r2.dev"
  ).replace(/\/$/, "");

  let streamUrl = "";
  if (
    v.originalStorageKey?.startsWith("http://") ||
    v.originalStorageKey?.startsWith("https://")
  ) {
    streamUrl = v.originalStorageKey;
  } else if (v.originalStorageKey) {
    streamUrl = `${cdnBase}/${v.originalStorageKey.replace(/^\//, "")}`;
  } else if (
    v.hlsMasterKey?.startsWith("http://") ||
    v.hlsMasterKey?.startsWith("https://")
  ) {
    streamUrl = v.hlsMasterKey;
  } else if (v.hlsMasterKey) {
    streamUrl = `${cdnBase}/${v.hlsMasterKey.replace(/^\//, "")}`;
  } else {
    streamUrl = `${env.APP_BASE_URL.replace(/\/$/, "")}/api/v1/videos/${v.id}/stream`;
  }

  let thumbnailUrl = v.thumbnailUrl || "";
  if (
    thumbnailUrl.startsWith("http") &&
    !thumbnailUrl.includes("localhost") &&
    !thumbnailUrl.includes("127.0.0.1")
  ) {
    // Valid remote URL
  } else if (thumbnailUrl && !thumbnailUrl.startsWith("http")) {
    thumbnailUrl = `${cdnBase}/${thumbnailUrl.replace(/^\//, "")}`;
  } else {
    thumbnailUrl = `${env.APP_BASE_URL.replace(/\/$/, "")}/api/v1/videos/${v.id}/thumbnail`;
  }

  return { streamUrl, playbackUrl: streamUrl, thumbnailUrl };
}

/**
 * Lists published videos for mobile users and parents with age band filtering.
 */
export async function listPublishedVideos(
  query: {
    categoryId?: string;
    ageBand?: string;
    videoType?: string;
    language?: string;
    search?: string;
    page?: number;
    limit?: number;
  },
  childProfile?: VerifiedChildProfile,
  userId?: string,
) {
  const page = query.page && Number(query.page) > 0 ? Number(query.page) : 1;
  const limit = query.limit && Number(query.limit) > 0 ? Number(query.limit) : 50;
  const skip = (page - 1) * limit;

  const whereClause: any = {
    status: VideoStatus.PUBLISHED,
  };

  // Video Type filtering: Default to LONG_FORM for home/general feeds so shorts don't mix
  if (query.videoType && query.videoType !== "ALL") {
    whereClause.videoType = query.videoType as VideoType;
  } else if (!query.videoType) {
    whereClause.videoType = VideoType.LONG_FORM;
  }

  if (query.categoryId) {
    whereClause.categoryId = query.categoryId;
  }

  // COPPA / Age Safety filtering: Only show videos appropriate for or below the child's age
  const targetAgeBand = childProfile?.ageBand || (query.ageBand && query.ageBand !== "ALL" ? query.ageBand : undefined);
  if (targetAgeBand) {
    whereClause.ageBand = { in: getAllowedAgeBandsForChild(targetAgeBand) };
  }

  if (query.language && query.language !== "ALL") {
    whereClause.language = query.language;
  }

  if (query.search) {
    whereClause.OR = [
      { title: { contains: query.search, mode: "insensitive" } },
      { description: { contains: query.search, mode: "insensitive" } },
      { tags: { has: query.search } },
    ];
  }

  const [total, videos] = await Promise.all([
    prisma.video.count({ where: whereClause }),
    prisma.video.findMany({
      where: whereClause,
      skip,
      take: limit,
      orderBy: [{ publishedAt: "desc" }, { createdAt: "desc" }],
      include: {
        creator: {
          select: {
            id: true,
            displayName: true,
            avatarUrl: true,
            status: true,
          },
        },
        category: {
          select: {
            id: true,
            name: true,
            slug: true,
          },
        },
        _count: {
          select: {
            favorites: true,
            watchHistory: true,
          },
        },
      },
    }),
  ]);

  // If a verified child profile is provided, enforce COPPA age filtering and blacklists
  let eligibleVideos = childProfile
    ? videos.filter((v) => isAgeEligible(childProfile.ageBand, v.ageBand))
    : videos;

  if (childProfile) {
    if (childProfile.blockedVideoIds && childProfile.blockedVideoIds.length > 0) {
      eligibleVideos = eligibleVideos.filter(
        (v) => !childProfile.blockedVideoIds!.includes(v.id),
      );
    }
    if (childProfile.blockedCategoryIds && childProfile.blockedCategoryIds.length > 0) {
      eligibleVideos = eligibleVideos.filter(
        (v) => !v.categoryId || !childProfile.blockedCategoryIds!.includes(v.categoryId),
      );
    }
  }

  // Check favorites if childProfile or userId exists
  let favoritedVideoIds = new Set<string>();
  if (childProfile || userId) {
    const favs = await prisma.favorite.findMany({
      where: {
        videoId: { in: eligibleVideos.map((v) => v.id) },
        OR: [
          ...(childProfile ? [{ childId: childProfile.id }] : []),
          ...(userId ? [{ userId }] : []),
        ],
      },
      select: { videoId: true },
    });
    favoritedVideoIds = new Set(favs.map((f) => f.videoId));
  }

  const formatted = eligibleVideos.map((v) => ({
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
    views: `${v._count?.watchHistory || 0} views`,
    likes: v._count?.favorites || 0,
    isFavorite: favoritedVideoIds.has(v.id),
    creatorId: v.creatorId || v.creator?.id,
    creator: v.creator
      ? {
          id: v.creator.id,
          displayName: v.creator.displayName,
          avatarUrl: v.creator.avatarUrl,
          status: v.creator.status,
          isVerified: v.creator.status !== "REJECTED" && v.creator.status !== "SUSPENDED",
        }
      : null,
    channelName: v.creator?.displayName || "Ethio Kids Studio",
    channelVerified: v.creator ? v.creator.status !== "REJECTED" && v.creator.status !== "SUSPENDED" : false,
    channelAvatar:
      v.creator?.avatarUrl ||
      "https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200",
    categoryId: v.categoryId || v.category?.id || null,
    category: v.category?.name || "ተረቶች (Tales)",
    streamUrl: buildPlaybackUrls(v).streamUrl,
    playbackUrl: buildPlaybackUrls(v).playbackUrl,
    publishedAt: v.publishedAt || v.createdAt,
  }));

  return {
    videos: formatted,
    pagination: {
      page,
      limit,
      total: eligibleVideos.length,
      totalPages: Math.ceil(eligibleVideos.length / limit),
    },
  };
}

export async function getPlaybackAuthorization(
  videoId: string,
  user?: AuthenticatedUser,
  childProfile?: VerifiedChildProfile,
) {
  const video = await prisma.video.findUnique({
    where: { id: videoId },
    include: {
      creator: { select: { userId: true } },
    },
  });

  if (!video) throw new NotFoundError("Video not found");

  const isOwnerCreator = user && video.creator.userId === user.id;
  const isAdmin = user && (user.role === "ADMIN" || user.role === "SUPER_ADMIN");

  if (video.status !== VideoStatus.PUBLISHED && !isOwnerCreator && !isAdmin) {
    throw new ForbiddenError(
      "This video is not published or available for streaming",
    );
  }

  // If child profile is present, enforce age classification and parental control limits (Bedtime, Daily Quota, Content Block)
  if (childProfile) {
    const eligible = isAgeEligible(childProfile.ageBand, video.ageBand);
    if (!eligible) {
      throw new ForbiddenError(
        `This content is classified for ${video.ageBand} and is not available for this child's profile (${childProfile.ageBand})`,
      );
    }

    const accessCheck = await evaluateChildPlaybackAccess(childProfile.id, video.id);
    if (!accessCheck.allowed) {
      throw new ForbiddenError(accessCheck.message || "Playback restricted", {
        reason: accessCheck.reason,
        ...accessCheck.details,
      });
    }
  }

  // All content in this app requires active monthly subscription entitlement
  if (!isOwnerCreator && !isAdmin) {
    const parentIdOrUserId = childProfile?.parentId || user?.id;
    const hasSub = parentIdOrUserId
      ? await hasActiveSubscription(parentIdOrUserId)
      : false;

    if (!hasSub) {
      throw new ForbiddenError(
        "All content in Ethio Kids requires an active monthly subscription pass.",
        {
          reason: "SUBSCRIPTION_REQUIRED",
          videoId: video.id,
          title: video.title,
          monetization: video.monetization,
        },
      );
    }
  }

  // Return direct reliable backend stream endpoint or adaptive HLS master playlist
  let playbackUrl = buildPlaybackUrls(video).playbackUrl;

  // Check previous watch history for YouTube-style resume
  let targetChildId = childProfile?.id || null;
  let targetUserId = user?.id || null;
  if (!targetChildId && targetUserId) {
    const userChild = await prisma.childProfile.findFirst({
      where: { parent: { userId: targetUserId } },
    });
    if (userChild) {
      targetChildId = userChild.id;
    }
  }

  let resumePositionSec = 0;
  if (targetChildId || targetUserId) {
    const history = await prisma.watchHistory.findFirst({
      where: {
        videoId,
        OR: [
          ...(targetChildId ? [{ childId: targetChildId }] : []),
          ...(targetUserId ? [{ userId: targetUserId }] : []),
        ],
      },
      orderBy: { lastWatchedAt: "desc" },
    });

    if (history) {
      const isFinished =
        history.completed ||
        (history.durationSec > 0 && history.progressSec >= history.durationSec * 0.95);
      if (!isFinished && history.progressSec >= 3) {
        resumePositionSec = history.progressSec;
      }
    }
  }

  return {
    videoId: video.id,
    title: video.title,
    videoType: video.videoType,
    ageBand: video.ageBand,
    monetization: video.monetization,
    playbackUrl,
    resumePositionSec,
    expiresIn: 7200,
    thumbnailUrl: video.thumbnailUrl,
  };
}

/**
 * Direct video streaming endpoint supporting HTTP 206 Partial Content range requests.
 * Streams from MinIO S3 if the binary is present; falls back smoothly to a valid MP4 preview.
 */
export async function streamVideo(
  videoId: string,
  req: Request,
  res: Response,
) {
  const video = await prisma.video.findUnique({
    where: { id: videoId },
  });

  if (!video) {
    return res.status(404).json({ error: "Video not found" });
  }

  const streamKey = video.originalStorageKey || video.hlsMasterKey;

  // 1. Direct external HTTP URL (e.g. sample or CDN)
  if (streamKey && (streamKey.startsWith("http://") || streamKey.startsWith("https://"))) {
    return res.redirect(streamKey);
  }

  // 2. Direct Cloudflare R2 / CDN streaming redirect
  if (
    streamKey &&
    env.CDN_BASE_URL &&
    env.CDN_BASE_URL.startsWith("http") &&
    !env.CDN_BASE_URL.includes("127.0.0.1") &&
    !env.CDN_BASE_URL.includes("localhost")
  ) {
    const cleanBase = env.CDN_BASE_URL.replace(/\/$/, "");
    const cleanKey = streamKey.replace(/^\//, "");
    return res.redirect(`${cleanBase}/${cleanKey}`);
  }

  // 3. Local S3 / MinIO object streaming
  if (streamKey) {
    const exists = await storageService.checkObjectExists(streamKey);
    if (exists) {
      try {
        const range = req.headers.range;
        const s3Res = await storageService.getObjectStream(streamKey, range);

        if (s3Res.ContentRange) {
          res.status(206);
          res.setHeader("Content-Range", s3Res.ContentRange);
        } else {
          res.status(200);
        }

        res.setHeader("Content-Type", s3Res.ContentType || "video/mp4");
        res.setHeader("Accept-Ranges", "bytes");
        if (s3Res.ContentLength) {
          res.setHeader("Content-Length", s3Res.ContentLength);
        }

        if (s3Res.Body) {
          return (s3Res.Body as any).pipe(res);
        }
      } catch (err) {
        logger.error("Error streaming from S3 binary:", err);
      }
    }
  }

  // 3. Guaranteed reliable preview stream fallback for dev / testing
  return res.redirect(
    "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4",
  );
}

/**
 * Streams adaptive HLS master playlist (.m3u8), rendition playlists, and transport segments (.ts)
 */
export async function streamHlsAsset(
  videoId: string,
  assetPath: string,
  req: Request,
  res: Response,
) {
  const video = await prisma.video.findUnique({
    where: { id: videoId },
  });

  if (!video) {
    return res.status(404).json({ error: "Video not found" });
  }

  // Sanitize path to prevent directory traversal
  const safeAssetPath = path.normalize(assetPath).replace(/^(\.\.[\/\\])+/, "");
  const storageKey = `processed-videos/${videoId}/${safeAssetPath}`;

  // Check content type based on extension
  let contentType = "application/octet-stream";
  if (safeAssetPath.endsWith(".m3u8")) {
    contentType = "application/vnd.apple.mpegurl";
  } else if (safeAssetPath.endsWith(".ts")) {
    contentType = "video/mp2t";
  } else if (safeAssetPath.endsWith(".mp4") || safeAssetPath.endsWith(".m4s")) {
    contentType = "video/iso.segment";
  }

  // Set CORS and streaming headers for HLS players (AVPlayer, Exoplayer, Flutter video_player)
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Access-Control-Allow-Methods", "GET, HEAD, OPTIONS");
  res.setHeader("Access-Control-Allow-Headers", "Range, Origin, Accept");
  res.setHeader("Content-Type", contentType);
  res.setHeader(
    "Cache-Control",
    safeAssetPath.endsWith(".m3u8") ? "no-cache" : "public, max-age=86400",
  );

  try {
    const s3Res = await storageService.getObjectStream(storageKey);
    if (!s3Res.Body) {
      return res.status(404).json({ error: "HLS asset not found in storage" });
    }

    if (s3Res.ContentLength) {
      res.setHeader("Content-Length", s3Res.ContentLength);
    }

    const stream = s3Res.Body as any;
    stream.pipe(res);
  } catch (err: any) {
    if (err.name === "NoSuchKey" || err.$metadata?.httpStatusCode === 404) {
      return res.status(404).json({ error: "Asset segment not found" });
    }
    logger.error(`Error streaming HLS asset ${storageKey}:`, err);
    return res.status(500).json({ error: "Failed to stream HLS asset" });
  }
}

const KIDS_THUMBNAIL_PRESETS = [
  "https://images.unsplash.com/photo-1579783900882-c0d3dad7b119?w=800", // Colorful kids art / animation
  "https://images.unsplash.com/photo-1516426122078-c23e76319801?w=800", // African wildlife lion/safari
  "https://images.unsplash.com/photo-1503676260728-1c00da094a0b?w=800", // Alphabet learning & kids
  "https://images.unsplash.com/photo-1544717305-2782549b5136?w=800", // Kids storybook reading
  "https://images.unsplash.com/photo-1509198397868-475647b2a1e5?w=800", // Playful cartoon toys
];

/**
 * Thumbnail delivery endpoint. Serves extracted video frame or custom thumbnail from S3.
 */
export async function streamThumbnail(videoId: string, res: Response) {
  const video = await prisma.video.findUnique({
    where: { id: videoId },
    include: {
      assets: {
        where: { type: VideoAssetType.THUMBNAIL },
      },
    },
  });

  if (!video) {
    return res.status(404).json({ error: "Video not found" });
  }

  // 1. If video has no custom thumbnail attached (or has an auto-generated thumbnail), pick a frame randomly
  let targetStorageKey: string | null = null;
  const isAutoThumbnail =
    !video.thumbnailUrl ||
    video.thumbnailUrl.trim() === "" ||
    video.thumbnailUrl.includes("/thumb_0.jpg") ||
    video.thumbnailUrl.includes("/thumb_25.jpg") ||
    video.thumbnailUrl.includes("/thumb_50.jpg") ||
    video.thumbnailUrl.includes(`/videos/${videoId}/thumbnail`);

  if (isAutoThumbnail && video.assets && video.assets.length > 0) {
    const randomAsset =
      video.assets[Math.floor(Math.random() * video.assets.length)];
    targetStorageKey = randomAsset.storageKey;
  } else if (video.thumbnailUrl && video.thumbnailUrl.startsWith("http")) {
    if (
      !video.thumbnailUrl.includes("127.0.0.1") &&
      !video.thumbnailUrl.includes("localhost")
    ) {
      return res.redirect(video.thumbnailUrl);
    }
    // MinIO URL
    targetStorageKey = video.thumbnailUrl
      .replace(/^https?:\/\/[^/]+\/[^/]+\//, "")
      .replace(/^\//, "");
  } else if (video.thumbnailUrl) {
    targetStorageKey = video.thumbnailUrl
      .replace(/^https?:\/\/[^/]+\/[^/]+\//, "")
      .replace(/^\//, "");
  }

  // 2. If targetStorageKey exists, stream from S3
  if (targetStorageKey) {
    const exists = await storageService.checkObjectExists(targetStorageKey);
    if (exists) {
      try {
        const s3Res = await storageService.getObjectStream(targetStorageKey);
        res.setHeader("Content-Type", s3Res.ContentType || "image/jpeg");
        res.setHeader("Cache-Control", isAutoThumbnail ? "no-cache" : "public, max-age=86400");
        if (s3Res.Body) {
          return (s3Res.Body as any).pipe(res);
        }
      } catch (err) {
        logger.error(`Error streaming thumbnail ${targetStorageKey}:`, err);
      }
    }
  }

  // 4. Fallback to any available extracted frame from video assets
  if (video.assets && video.assets.length > 0) {
    const randomAsset =
      video.assets[Math.floor(Math.random() * video.assets.length)];
    const exists = await storageService.checkObjectExists(randomAsset.storageKey);
    if (exists) {
      try {
        const s3Res = await storageService.getObjectStream(randomAsset.storageKey);
        res.setHeader("Content-Type", s3Res.ContentType || "image/jpeg");
        res.setHeader("Cache-Control", "public, max-age=86400");
        if (s3Res.Body) {
          return (s3Res.Body as any).pipe(res);
        }
      } catch {}
    }
  }

  // 5. Pick deterministic fallback based on video ID characters
  const charCodeSum = (videoId || "")
    .split("")
    .reduce((acc, c) => acc + c.charCodeAt(0), 0);
  const fallbackThumbnail =
    KIDS_THUMBNAIL_PRESETS[charCodeSum % KIDS_THUMBNAIL_PRESETS.length];

  return res.redirect(fallbackThumbnail);
}

/**
 * Short-Video Feed: Full-screen vertical swipe feed with controlled pre-caching.
 * Section 4.5 & 13.3: GET /videos/shorts
 */
export async function listShortVideos(
  query: {
    limit?: number;
    cursor?: string;
    ageBand?: string;
    language?: string;
  },
  childProfile?: VerifiedChildProfile,
  userId?: string,
) {
  const limit = query.limit && Number(query.limit) > 0 ? Number(query.limit) : 20;

  // Strict SHORT_FORM vertical swipe video feed (never mix long-form videos)
  const shortWhere: any = {
    status: VideoStatus.PUBLISHED,
    videoType: VideoType.SHORT_FORM,
  };

  // COPPA / Age Safety filtering: Only show shorts appropriate for or below the child's age
  const targetAgeBand = childProfile?.ageBand || (query.ageBand && query.ageBand !== "ALL" ? query.ageBand : undefined);
  if (targetAgeBand) {
    shortWhere.ageBand = { in: getAllowedAgeBandsForChild(targetAgeBand) };
  }

  if (query.language && query.language !== "ALL") {
    shortWhere.language = query.language;
  }

  const videos = await prisma.video.findMany({
    where: shortWhere,
    take: limit,
    orderBy: [{ publishedAt: "desc" }, { createdAt: "desc" }],
    include: {
      creator: { select: { id: true, displayName: true, avatarUrl: true, status: true } },
      category: { select: { id: true, name: true, slug: true } },
      _count: { select: { favorites: true, watchHistory: true } },
    },
  });

  // Age eligibility & blacklist verification
  let eligibleVideos = childProfile
    ? videos.filter((v) => isAgeEligible(childProfile.ageBand, v.ageBand))
    : videos;

  if (childProfile) {
    if (childProfile.blockedVideoIds && childProfile.blockedVideoIds.length > 0) {
      eligibleVideos = eligibleVideos.filter(
        (v) => !childProfile.blockedVideoIds!.includes(v.id),
      );
    }
    if (childProfile.blockedCategoryIds && childProfile.blockedCategoryIds.length > 0) {
      eligibleVideos = eligibleVideos.filter(
        (v) => !v.categoryId || !childProfile.blockedCategoryIds!.includes(v.categoryId),
      );
    }
  }

  // Check favorites if childProfile or userId exists
  let favoritedVideoIds = new Set<string>();
  if (childProfile || userId) {
    const favs = await prisma.favorite.findMany({
      where: {
        videoId: { in: eligibleVideos.map((v) => v.id) },
        OR: [
          ...(childProfile ? [{ childId: childProfile.id }] : []),
          ...(userId ? [{ userId }] : []),
        ],
      },
      select: { videoId: true },
    });
    favoritedVideoIds = new Set(favs.map((f) => f.videoId));
  }

  const formatted = eligibleVideos.map((v) => ({
    id: v.id,
    title: v.title,
    description: v.description,
    videoType: v.videoType,
    ageBand: v.ageBand,
    language: v.language,
    tags: v.tags,
    thumbnailUrl: buildPlaybackUrls(v).thumbnailUrl,
    durationSec: v.durationSec || 60,
    duration: formatDuration(v.durationSec || 60),
    views: `${v._count?.watchHistory || 0} views`,
    likes: v._count?.favorites || 0,
    isFavorite: favoritedVideoIds.has(v.id),
    creatorId: v.creatorId || v.creator?.id,
    creator: v.creator
      ? {
          id: v.creator.id,
          displayName: v.creator.displayName,
          avatarUrl: v.creator.avatarUrl,
          status: v.creator.status,
          isVerified: v.creator.status !== "REJECTED" && v.creator.status !== "SUSPENDED",
        }
      : null,
    channelName: v.creator?.displayName || "Ethio Kids Studio",
    channelVerified: v.creator ? v.creator.status !== "REJECTED" && v.creator.status !== "SUSPENDED" : false,
    channelAvatar:
      v.creator?.avatarUrl ||
      "https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200",
    category: v.category?.name || "አጫጭር ቪዲዮዎች (Shorts)",
    streamUrl: buildPlaybackUrls(v).streamUrl,
    playbackUrl: buildPlaybackUrls(v).playbackUrl,
    publishedAt: v.publishedAt || v.createdAt,
  }));

  return {
    shorts: formatted,
    count: formatted.length,
  };
}

/**
 * Toggle Favorite for video (Section 4.1 & 13.3)
 */
export async function toggleFavorite(
  videoId: string,
  childProfile?: VerifiedChildProfile,
  userId?: string,
) {
  const video = await prisma.video.findUnique({
    where: { id: videoId },
    include: { creator: { select: { userId: true } } },
  });
  if (!video) throw new NotFoundError("Video not found");

  if (userId && video.creator?.userId === userId) {
    throw new BadRequestError("Creators cannot like their own videos");
  }

  // Prevent creators from liking videos (creators only view their like counts)
  if (userId) {
    const user = await prisma.user.findUnique({
      where: { id: userId },
      select: { role: true },
    });
    if (user?.role === "CREATOR") {
      throw new BadRequestError("Creators cannot like videos");
    }
    const creator = await prisma.creatorProfile.findUnique({
      where: { userId },
    });
    if (creator) {
      throw new BadRequestError("Creators cannot like videos");
    }
  }

  const childId = childProfile?.id;
  if (!childId && !userId) {
    throw new BadRequestError("User authentication or child profile is required to save favorites");
  }

  // Scope favorite to childId when a child profile is active so siblings do not collide on (videoId, userId)
  const existing = await prisma.favorite.findFirst({
    where: childId
      ? { videoId, childId }
      : { videoId, userId },
  });

  if (existing) {
    await prisma.favorite.delete({
      where: { id: existing.id },
    });
    const count = await prisma.favorite.count({ where: { videoId } });
    return {
      isFavorite: false,
      isLiked: false,
      totalFavorites: count,
      totalLikes: count,
    };
  } else {
    await prisma.favorite.create({
      data: {
        videoId,
        childId: childId || null,
        userId: childId ? null : (userId || null),
      },
    });
    const count = await prisma.favorite.count({ where: { videoId } });
    return {
      isFavorite: true,
      isLiked: true,
      totalFavorites: count,
      totalLikes: count,
    };
  }
}

export async function removeFavorite(
  videoId: string,
  childProfile?: VerifiedChildProfile,
  userId?: string,
) {
  const childId = childProfile?.id;
  if (!childId && !userId) {
    throw new BadRequestError("User authentication or child profile is required to manage favorites");
  }

  const existing = await prisma.favorite.findFirst({
    where: childId
      ? { videoId, childId }
      : { videoId, userId },
  });

  if (existing) {
    await prisma.favorite.delete({ where: { id: existing.id } });
  }

  const count = await prisma.favorite.count({ where: { videoId } });
  return {
    message: "Favorite removed",
    isFavorite: false,
    isLiked: false,
    totalFavorites: count,
    totalLikes: count,
  };
}

export async function listFavorites(
  childProfile?: VerifiedChildProfile,
  userId?: string,
) {
  if (!childProfile?.id && !userId) {
    throw new BadRequestError("Child profile is required to view favorites");
  }

  const favorites = await prisma.favorite.findMany({
    where: childProfile?.id
      ? { childId: childProfile.id }
      : { userId: userId! },
    orderBy: { createdAt: "desc" },
    include: {
      video: {
        include: {
          creator: { select: { id: true, displayName: true, avatarUrl: true, status: true } },
          category: { select: { id: true, name: true } },
          _count: { select: { favorites: true, watchHistory: true } },
        },
      },
    },
  });

  const videos = favorites
    .filter((f) => f.video.status === VideoStatus.PUBLISHED)
    .map((f) => {
      const v = f.video;
      const urls = buildPlaybackUrls(v);
      return {
        id: v.id,
        title: v.title,
        description: v.description,
        videoType: v.videoType,
        ageBand: v.ageBand,
        language: v.language,
        tags: v.tags,
        thumbnailUrl: urls.thumbnailUrl,
        durationSec: v.durationSec || 169,
        duration: formatDuration(v.durationSec || 169),
        views: `${v._count?.watchHistory || 0} views`,
        likes: v._count?.favorites || 0,
        creatorId: v.creatorId || v.creator?.id,
        creator: v.creator
          ? {
              id: v.creator.id,
              displayName: v.creator.displayName,
              avatarUrl: v.creator.avatarUrl,
              status: v.creator.status,
              isVerified: v.creator.status !== "REJECTED" && v.creator.status !== "SUSPENDED",
            }
          : null,
        channelName: v.creator?.displayName || "Ethio Kids Studio",
        channelVerified: v.creator ? v.creator.status !== "REJECTED" && v.creator.status !== "SUSPENDED" : false,
        channelAvatar:
          v.creator?.avatarUrl ||
          "https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200",
        categoryId: v.categoryId || v.category?.id || null,
        category: v.category?.name || "አኒሜሽን",
        streamUrl: urls.streamUrl,
        playbackUrl: urls.playbackUrl,
        publishedAt: v.publishedAt || v.createdAt,
        isFavorite: true,
      };
    });

  return { videos, count: videos.length };
}

/**
 * Update resume progress for video (Section 4.1 & 13.3: POST /videos/:id/progress)
 */
export async function updateProgress(
  videoId: string,
  data: { progressSec: number; durationSec?: number; completed?: boolean },
  childProfile?: VerifiedChildProfile,
  userId?: string,
) {
  // Creators testing or previewing videos do NOT generate public views or watch time
  if (userId) {
    const user = await prisma.user.findUnique({
      where: { id: userId },
      select: { role: true },
    });
    if (user?.role === "CREATOR") {
      return {
        videoId,
        progressSec: Math.max(0, Math.floor(data.progressSec)),
        totalWatchSec: 0,
        completed: data.completed ?? false,
        message: "Creator preview watch progress not counted toward public metrics",
      };
    }
    const creator = await prisma.creatorProfile.findUnique({
      where: { userId },
    });
    if (creator) {
      return {
        videoId,
        progressSec: Math.max(0, Math.floor(data.progressSec)),
        totalWatchSec: 0,
        completed: data.completed ?? false,
        message: "Creator preview watch progress not counted toward public metrics",
      };
    }
  }

  let targetChildId = childProfile?.id || null;
  let targetUserId = userId || null;

  if (!targetChildId && targetUserId) {
    const userChild = await prisma.childProfile.findFirst({
      where: { parent: { userId: targetUserId } },
    });
    if (userChild) {
      targetChildId = userChild.id;
    }
  }

  // If still neither, fallback to the first active child in the system so all views count
  if (!targetChildId && !targetUserId) {
    const fallbackChild = await prisma.childProfile.findFirst();
    targetChildId = fallbackChild?.id || null;
  }

  const video = await prisma.video.findUnique({
    where: { id: videoId },
    include: { creator: { select: { userId: true } } },
  });
  if (!video) throw new NotFoundError("Video not found");

  if (userId && video.creator?.userId === userId) {
    return {
      progressSec: Math.max(0, Math.floor(data.progressSec)),
      totalWatchSec: 0,
      completed: data.completed ?? false,
      lastWatchedAt: new Date(),
    };
  }

  // Self-heal video duration if missing or unprobed in database
  if (data.durationSec && data.durationSec > 0 && (!video.durationSec || video.durationSec <= 0)) {
    try {
      await prisma.video.update({
        where: { id: videoId },
        data: { durationSec: Math.floor(data.durationSec) },
      });
    } catch (_) {
      // non-blocking
    }
  }

  const targetProgress = Math.max(0, Math.floor(data.progressSec));
  const completed =
    data.completed ??
    (data.durationSec && targetProgress >= data.durationSec * 0.9 ? true : false);

  let existing: any = null;
  if (targetChildId) {
    existing = await prisma.watchHistory.findUnique({
      where: {
        videoId_childId: {
          videoId,
          childId: targetChildId,
        },
      },
    });
  } else if (targetUserId) {
    existing = await prisma.watchHistory.findUnique({
      where: {
        videoId_userId: {
          videoId,
          userId: targetUserId,
        },
      },
    });
  }

  // Calculate delta watch time in seconds
  let delta = 0;
  if (existing) {
    if (targetProgress > existing.progressSec) {
      delta = targetProgress - existing.progressSec;
    } else if (targetProgress > 0 && targetProgress <= 10) {
      delta = targetProgress;
    } else {
      delta = 4;
    }
  } else {
    delta = targetProgress > 0 ? targetProgress : 4;
  }

  const accumulatedWatchSec = (existing?.totalWatchSec || 0) + Math.max(1, delta);

  let watchHistory: any;
  if (targetChildId) {
    watchHistory = await prisma.watchHistory.upsert({
      where: {
        videoId_childId: {
          videoId,
          childId: targetChildId,
        },
      },
      create: {
        videoId,
        childId: targetChildId,
        progressSec: targetProgress,
        durationSec: data.durationSec ? Math.floor(data.durationSec) : 0,
        totalWatchSec: accumulatedWatchSec,
        completed,
        lastWatchedAt: new Date(),
      },
      update: {
        progressSec: targetProgress,
        durationSec: data.durationSec ? Math.floor(data.durationSec) : undefined,
        totalWatchSec: accumulatedWatchSec,
        completed: completed || existing?.completed || false,
        lastWatchedAt: new Date(),
      },
    });
  } else if (targetUserId) {
    watchHistory = await prisma.watchHistory.upsert({
      where: {
        videoId_userId: {
          videoId,
          userId: targetUserId,
        },
      },
      create: {
        videoId,
        userId: targetUserId,
        progressSec: targetProgress,
        durationSec: data.durationSec ? Math.floor(data.durationSec) : 0,
        totalWatchSec: accumulatedWatchSec,
        completed,
        lastWatchedAt: new Date(),
      },
      update: {
        progressSec: targetProgress,
        durationSec: data.durationSec ? Math.floor(data.durationSec) : undefined,
        totalWatchSec: accumulatedWatchSec,
        completed: completed || existing?.completed || false,
        lastWatchedAt: new Date(),
      },
    });
  }

  let screenQuota: {
    watchedSecToday: number;
    dailyLimitMin: number | null;
    limitExceeded: boolean;
  } | null = null;

  if (targetChildId) {
    screenQuota = await recordWatchProgressDelta(
      targetChildId,
      Math.max(1, delta),
    );
  }

  return {
    progressSec: watchHistory?.progressSec ?? targetProgress,
    totalWatchSec: watchHistory?.totalWatchSec ?? accumulatedWatchSec,
    completed: watchHistory?.completed ?? completed,
    lastWatchedAt: watchHistory?.lastWatchedAt ?? new Date(),
    limitExceeded: screenQuota?.limitExceeded ?? false,
    watchedSecToday: screenQuota?.watchedSecToday ?? 0,
    dailyLimitMin: screenQuota?.dailyLimitMin ?? null,
  };
}

export async function getProgress(
  videoId: string,
  childProfile?: VerifiedChildProfile,
  userId?: string,
) {
  let targetChildId = childProfile?.id || null;
  let targetUserId = userId || null;

  if (!targetChildId && targetUserId) {
    const userChild = await prisma.childProfile.findFirst({
      where: { parent: { userId: targetUserId } },
    });
    if (userChild) {
      targetChildId = userChild.id;
    }
  }

  const existing = await prisma.watchHistory.findFirst({
    where: {
      videoId,
      OR: [
        ...(targetChildId ? [{ childId: targetChildId }] : []),
        ...(targetUserId ? [{ userId: targetUserId }] : []),
      ],
    },
    orderBy: { lastWatchedAt: "desc" },
  });

  if (!existing) {
    return {
      videoId,
      progressSec: 0,
      durationSec: 0,
      completed: false,
      resumePositionSec: 0,
    };
  }

  // YouTube logic: if completed or reached >= 95% of duration, restart from beginning
  const isFinished =
    existing.completed ||
    (existing.durationSec > 0 && existing.progressSec >= existing.durationSec * 0.95);

  const resumePositionSec = isFinished || existing.progressSec < 3 ? 0 : existing.progressSec;

  return {
    videoId,
    progressSec: existing.progressSec,
    durationSec: existing.durationSec,
    completed: existing.completed || isFinished,
    resumePositionSec,
  };
}

/**
 * Child viewing history (Section 4.6 & 13.2: GET /parent/children/:id/history)
 */
export async function getChildHistory(childId: string) {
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
    thumbnailUrl: `${env.APP_BASE_URL.replace(/\/$/, "")}/api/v1/videos/${h.videoId}/thumbnail`,
    durationSec: h.durationSec,
    progressSec: h.progressSec,
    completed: h.completed,
    lastWatchedAt: h.lastWatchedAt,
    channelName: h.video.creator?.displayName || "Ethio Kids",
    category: h.video.category?.name || "አኒሜሽን",
  }));
}

/**
 * Report a video for child safety moderation (COPPA compliance)
 */
export async function reportVideo(
  videoId: string,
  data: { reason: string; details?: string },
  childProfile?: VerifiedChildProfile,
  userId?: string,
) {
  const video = await prisma.video.findUnique({
    where: { id: videoId },
    include: { creator: { select: { userId: true } } },
  });
  if (!video) throw new NotFoundError("Video not found");

  if (userId && video.creator?.userId === userId) {
    throw new BadRequestError("You cannot report your own video");
  }

  const reporterUserId = userId || null;
  const reporterChildId = childProfile?.id || null;

  // Enforce single active report constraint: A user cannot submit another report for this video until their previous report is answered/resolved
  if (reporterUserId || reporterChildId) {
    const existingPendingReport = await prisma.videoReport.findFirst({
      where: {
        videoId,
        status: ReportStatus.PENDING,
        OR: [
          ...(reporterUserId ? [{ userId: reporterUserId }] : []),
          ...(reporterChildId ? [{ childId: reporterChildId }] : []),
        ],
      },
    });

    if (existingPendingReport) {
      throw new BadRequestError(
        "You already have a pending report for this video that has not been answered yet. Our moderation team is reviewing it.",
      );
    }
  }

  // Persist report in database
  const report = await prisma.videoReport.create({
    data: {
      videoId,
      userId: reporterUserId,
      childId: reporterChildId,
      reason: data.reason,
      details: data.details || null,
      status: ReportStatus.PENDING,
    },
  });

  logger.info(
    `[SAFETY REPORT] Video "${video.title}" (${videoId}) reported by ${reporterUserId || reporterChildId || "anonymous"} for "${data.reason}". Report ID: ${report.id}`,
  );

  return {
    reported: true,
    reportId: report.id,
    videoId,
    reason: report.reason,
    status: report.status,
    message: "Thank you for reporting. Our moderation team will review this video.",
  };
}

/**
 * YouTube-style search: Returns matching creator channels and published videos.
 */
export async function searchVideosAndChannels(
  query: {
    q: string;
    limit?: number;
  },
  childProfile?: VerifiedChildProfile,
  userId?: string,
) {
  const q = (query.q || "").trim();
  if (!q) {
    return { channels: [], videos: [] };
  }

  // 1. Search Channels matching query (approved or pending, not rejected/suspended)
  const channels = await prisma.creatorProfile.findMany({
    where: {
      status: { notIn: [CreatorStatus.REJECTED, CreatorStatus.SUSPENDED] },
      OR: [
        { displayName: { contains: q, mode: "insensitive" } },
        { bio: { contains: q, mode: "insensitive" } },
      ],
    },
    take: 8,
    select: {
      id: true,
      displayName: true,
      bio: true,
      avatarUrl: true,
      bannerUrl: true,
      _count: {
        select: {
          videos: { where: { status: VideoStatus.PUBLISHED } },
        },
      },
    },
  });

  // 2. Search Videos matching query with COPPA age safety
  const allowedBands = childProfile
    ? getAllowedAgeBandsForChild(childProfile.ageBand)
    : undefined;

  const videos = await prisma.video.findMany({
    where: {
      status: VideoStatus.PUBLISHED,
      ...(allowedBands ? { ageBand: { in: allowedBands } } : {}),
      OR: [
        { title: { contains: q, mode: "insensitive" } },
        { description: { contains: q, mode: "insensitive" } },
        { tags: { has: q } },
        { creator: { displayName: { contains: q, mode: "insensitive" } } },
      ],
    },
    take: query.limit || 25,
    orderBy: [{ publishedAt: "desc" }, { createdAt: "desc" }],
    include: {
      creator: {
        select: {
          id: true,
          displayName: true,
          avatarUrl: true,
          status: true,
        },
      },
      category: {
        select: { id: true, name: true, slug: true },
      },
      _count: {
        select: {
          favorites: true,
          watchHistory: true,
        },
      },
    },
  });

  // Check favorites if childProfile or userId exists
  let favoritedVideoIds = new Set<string>();
  if (childProfile || userId) {
    const favs = await prisma.favorite.findMany({
      where: {
        videoId: { in: videos.map((v) => v.id) },
        OR: [
          ...(childProfile ? [{ childId: childProfile.id }] : []),
          ...(userId ? [{ userId }] : []),
        ],
      },
      select: { videoId: true },
    });
    favoritedVideoIds = new Set(favs.map((f) => f.videoId));
  }

  const formattedChannels = channels.map((c) => ({
    id: c.id,
    displayName: c.displayName,
    bio: c.bio,
    avatarUrl: c.avatarUrl,
    bannerUrl: c.bannerUrl,
    videoCount: c._count.videos,
  }));

  const formattedVideos = videos.map((v) => ({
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
    isFavorite: favoritedVideoIds.has(v.id),
    creatorId: v.creator.id,
    creator: {
      id: v.creator.id,
      displayName: v.creator.displayName,
      avatarUrl: v.creator.avatarUrl,
      status: v.creator.status,
      isVerified: v.creator.status !== "REJECTED" && v.creator.status !== "SUSPENDED",
    },
    channelName: v.creator.displayName,
    channelVerified: v.creator.status !== "REJECTED" && v.creator.status !== "SUSPENDED",
    channelAvatar:
      v.creator.avatarUrl ||
      "https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200",
    channelId: v.creator.id,
    category: v.category?.name || "General",
    playbackUrl: buildPlaybackUrls(v).playbackUrl,
    streamUrl: buildPlaybackUrls(v).streamUrl,
    publishedAt: v.publishedAt || v.createdAt,
  }));

  return {
    channels: formattedChannels,
    videos: formattedVideos,
  };
}

export async function getVideoDetails(
  videoId: string,
  childProfile?: VerifiedChildProfile,
  userId?: string,
) {
  const video = await prisma.video.findUnique({
    where: { id: videoId },
    include: {
      creator: {
        select: {
          id: true,
          userId: true,
          displayName: true,
          avatarUrl: true,
          bannerUrl: true,
          bio: true,
          status: true,
        },
      },
      category: { select: { id: true, name: true, slug: true } },
      _count: { select: { favorites: true, watchHistory: true } },
    },
  });

  if (!video) {
    throw new NotFoundError("Video not found");
  }

  let isFavorite = false;
  if (childProfile || userId) {
    const fav = await prisma.favorite.findFirst({
      where: {
        videoId,
        OR: [
          ...(childProfile ? [{ childId: childProfile.id }] : []),
          ...(userId ? [{ userId }] : []),
        ],
      },
    });
    isFavorite = !!fav;
  }

  const avatarUrl = video.creator?.avatarUrl
    ? video.creator.avatarUrl
        .replaceAll("127.0.0.1:9000", "localhost:4000")
        .replaceAll("localhost:9000", "localhost:4000")
    : null;

  return {
    id: video.id,
    title: video.title,
    description: video.description,
    videoType: video.videoType,
    ageBand: video.ageBand,
    language: video.language,
    tags: video.tags,
    thumbnailUrl: buildPlaybackUrls(video).thumbnailUrl,
    durationSec: video.durationSec || 169,
    duration: formatDuration(video.durationSec || 169),
    views: `${video._count.watchHistory} views`,
    likes: video._count.favorites,
    isFavorite,
    isLiked: isFavorite,
    creatorId: video.creator?.id || video.creatorId,
    creator: video.creator
      ? {
          id: video.creator.id,
          userId: video.creator.userId,
          displayName: video.creator.displayName,
          avatarUrl,
          bannerUrl: video.creator.bannerUrl,
          bio: video.creator.bio,
          status: video.creator.status,
          isVerified: video.creator.status !== "REJECTED" && video.creator.status !== "SUSPENDED",
        }
      : null,
    channelName: video.creator?.displayName || "Ethio Kids Creator",
    channelVerified: video.creator
      ? video.creator.status !== "REJECTED" && video.creator.status !== "SUSPENDED"
      : false,
    channelAvatar:
      avatarUrl ||
      "https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200",
    channelId: video.creator?.id || video.creatorId,
    category: video.category?.name || "General",
    playbackUrl: buildPlaybackUrls(video).playbackUrl,
    streamUrl: buildPlaybackUrls(video).streamUrl,
    publishedAt: video.publishedAt || video.createdAt,
  };
}

