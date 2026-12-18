import { prisma } from "../../config/database";
import { env } from "../../config/env";
import { ReportStatus, DocumentStatus, PaymentStatus } from "@prisma/client";
import { NotFoundError, BadRequestError } from "../../errors/app-error";
import { activateSubscriptionForPlan } from "../subscription/subscription.service";
import { generateSignedPlaybackUrl, checkObjectExists, downloadFile } from "../../services/storage.service";
import { probeVideo } from "../../services/transcode.service";
import { logAdminAction } from "./audit.service";
import { getCreatorMonetizationSummary } from "../creator/monetization.service";
import { notifyUser } from "../notification/notification.service";
import fs from "fs";
import os from "os";
import path from "path";
import {
  UserListFilter,
  CreatorListFilter,
  UpdateUserStatusInput,
  RejectCreatorInput,
  GrantSubscriptionInput,
  RevokeSubscriptionInput,
} from "./admin.types";

export async function getDashboardStats() {
  const [
    totalUsers,
    totalParents,
    totalChildren,
    totalCreators,
    pendingCreators,
    totalVideos,
    pendingVideos,
    publishedVideos,
  ] = await Promise.all([
    prisma.user.count(),
    prisma.parentProfile.count(),
    prisma.childProfile.count({ where: { isActive: true } }),
    prisma.creatorProfile.count(),
    prisma.creatorProfile.count({ where: { status: "PENDING_REVIEW" } }),
    prisma.video.count(),
    prisma.video.count({ where: { status: "PENDING_REVIEW" } }),
    prisma.video.count({ where: { status: "PUBLISHED" } }),
  ]);

  const todayUtc = new Date();
  todayUtc.setUTCHours(0, 0, 0, 0);
  const start90d = new Date(todayUtc);
  start90d.setUTCDate(start90d.getUTCDate() - 89);
  const start90dKey = start90d.toISOString().slice(0, 10);

  const [
    recentUsers,
    usersLast90d,
    screenTimesLast90d,
    watchHistoriesLast90d,
  ] = await Promise.all([
    prisma.user.findMany({
      take: 5,
      orderBy: { createdAt: "desc" },
      select: {
        id: true,
        email: true,
        phone: true,
        role: true,
        status: true,
        createdAt: true,
        parentProfile: {
          select: {
            fullName: true,
          },
        },
        creatorProfile: {
          select: {
            displayName: true,
            status: true,
          },
        },
      },
    }),
    prisma.user.findMany({
      where: { createdAt: { gte: start90d } },
      select: { createdAt: true },
    }),
    prisma.childDailyScreenTime.findMany({
      where: { date: { gte: start90dKey } },
      select: { date: true, watchSec: true },
    }),
    prisma.watchHistory.findMany({
      where: { lastWatchedAt: { gte: start90d } },
      select: { lastWatchedAt: true, totalWatchSec: true },
    }),
  ]);

  const seriesMap = new Map<string, { watchMinutes: number; newUsers: number }>();
  for (let i = 0; i < 90; i++) {
    const d = new Date(start90d);
    d.setUTCDate(start90d.getUTCDate() + i);
    seriesMap.set(d.toISOString().slice(0, 10), { watchMinutes: 0, newUsers: 0 });
  }

  for (const u of usersLast90d) {
    const key = u.createdAt.toISOString().slice(0, 10);
    const bucket = seriesMap.get(key);
    if (bucket) bucket.newUsers += 1;
  }

  const dailyWatchSecMap = new Map<string, number>();
  for (const st of screenTimesLast90d) {
    dailyWatchSecMap.set(
      st.date,
      (dailyWatchSecMap.get(st.date) || 0) + (st.watchSec || 0),
    );
  }

  // Fallback to WatchHistory activity on days without ChildDailyScreenTime entries
  const historyDaySecMap = new Map<string, number>();
  for (const wh of watchHistoriesLast90d) {
    const key = wh.lastWatchedAt.toISOString().slice(0, 10);
    historyDaySecMap.set(
      key,
      (historyDaySecMap.get(key) || 0) + (wh.totalWatchSec || 0),
    );
  }

  for (const [dateKey, bucket] of seriesMap.entries()) {
    const sec = dailyWatchSecMap.get(dateKey) ?? historyDaySecMap.get(dateKey) ?? 0;
    bucket.watchMinutes = sec > 0 ? Math.max(1, Math.round(sec / 60)) : 0;
  }

  const activitySeries = Array.from(seriesMap.entries()).map(([date, vals]) => ({
    date,
    watchMinutes: vals.watchMinutes,
    newUsers: vals.newUsers,
  }));

  return {
    metrics: {
      totalUsers,
      totalParents,
      totalChildren,
      totalCreators,
      pendingCreators,
      totalVideos,
      pendingVideos,
      publishedVideos,
    },
    recentUsers,
    activitySeries,
  };
}

export async function listUsers(filter: UserListFilter) {
  const page = filter.page && filter.page > 0 ? filter.page : 1;
  const limit = filter.limit && filter.limit > 0 ? filter.limit : 10;
  const skip = (page - 1) * limit;

  const whereClause: Record<string, unknown> = {};

  if (filter.role) {
    whereClause.role = filter.role;
  }

  if (filter.status) {
    whereClause.status = filter.status;
  }

  if (filter.search) {
    whereClause.OR = [
      { email: { contains: filter.search, mode: "insensitive" } },
      { phone: { contains: filter.search, mode: "insensitive" } },
      {
        parentProfile: {
          fullName: { contains: filter.search, mode: "insensitive" },
        },
      },
      {
        creatorProfile: {
          displayName: { contains: filter.search, mode: "insensitive" },
        },
      },
    ];
  }

  const [total, users] = await Promise.all([
    prisma.user.count({ where: whereClause }),
    prisma.user.findMany({
      where: whereClause,
      skip,
      take: limit,
      orderBy: { createdAt: "desc" },
      select: {
        id: true,
        email: true,
        phone: true,
        role: true,
        status: true,
        emailVerifiedAt: true,
        phoneVerifiedAt: true,
        createdAt: true,
        updatedAt: true,
        parentProfile: {
          select: {
            id: true,
            fullName: true,
            preferredLang: true,
            _count: {
              select: { children: { where: { isActive: true } } },
            },
            subscriptions: {
              orderBy: { createdAt: "desc" },
              take: 1,
              select: {
                id: true,
                status: true,
                startDate: true,
                endDate: true,
                autoRenew: true,
                plan: {
                  select: {
                    id: true,
                    name: true,
                    slug: true,
                    interval: true,
                    priceEtb: true,
                    priceUsd: true,
                  },
                },
              },
            },
          },
        },
        creatorProfile: {
          select: {
            id: true,
            displayName: true,
            status: true,
          },
        },
      },
    }),
  ]);

  const mappedUsers = users.map((u) => {
    const latestSub = u.parentProfile?.subscriptions?.[0];
    const now = new Date();
    const isSubActive =
      latestSub?.status === "ACTIVE" && new Date(latestSub.endDate) > now;

    return {
      id: u.id,
      email: u.email,
      phone: u.phone,
      role: u.role,
      status: u.status,
      emailVerifiedAt: u.emailVerifiedAt,
      phoneVerifiedAt: u.phoneVerifiedAt,
      createdAt: u.createdAt,
      updatedAt: u.updatedAt,
      parentProfile: u.parentProfile
        ? {
            id: u.parentProfile.id,
            fullName: u.parentProfile.fullName,
            preferredLang: u.parentProfile.preferredLang,
            childrenCount: u.parentProfile._count?.children || 0,
          }
        : null,
      creatorProfile: u.creatorProfile,
      subscription: latestSub
        ? {
            id: latestSub.id,
            status: latestSub.status,
            planName: latestSub.plan.name,
            interval: latestSub.plan.interval,
            priceEtb: Number(latestSub.plan.priceEtb),
            priceUsd: latestSub.plan.priceUsd ? Number(latestSub.plan.priceUsd) : null,
            startDate: latestSub.startDate,
            endDate: latestSub.endDate,
            isActive: isSubActive,
            daysRemaining: Math.max(
              0,
              Math.ceil((new Date(latestSub.endDate).getTime() - now.getTime()) / (1000 * 60 * 60 * 24)),
            ),
          }
        : null,
    };
  });

  return {
    users: mappedUsers,
    pagination: {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
    },
  };
}

export async function getUserById(id: string) {
  const user = await prisma.user.findUnique({
    where: { id },
    select: {
      id: true,
      email: true,
      phone: true,
      role: true,
      status: true,
      emailVerifiedAt: true,
      phoneVerifiedAt: true,
      createdAt: true,
      updatedAt: true,
      parentProfile: {
        select: {
          id: true,
          fullName: true,
          avatarUrl: true,
          preferredLang: true,
          parentPinHash: true,
          createdAt: true,
          children: {
            where: { isActive: true },
            select: {
              id: true,
              nickname: true,
              avatarUrl: true,
              ageBand: true,
              languagePref: true,
              dailyLimitMin: true,
              bedtimeStart: true,
              bedtimeEnd: true,
              isActive: true,
              createdAt: true,
            },
          },
          subscriptions: {
            orderBy: { createdAt: "desc" },
            take: 5,
            select: {
              id: true,
              status: true,
              startDate: true,
              endDate: true,
              autoRenew: true,
              createdAt: true,
              plan: {
                select: {
                  id: true,
                  name: true,
                  slug: true,
                  interval: true,
                  priceEtb: true,
                  priceUsd: true,
                },
              },
            },
          },
          paymentTransactions: {
            orderBy: { createdAt: "desc" },
            take: 10,
            select: {
              id: true,
              reference: true,
              provider: true,
              amount: true,
              currency: true,
              status: true,
              createdAt: true,
            },
          },
        },
      },
      creatorProfile: {
        select: {
          id: true,
          displayName: true,
          bio: true,
          country: true,
          status: true,
          paymentPref: true,
          paymentAccount: true,
          paymentPhone: true,
          createdAt: true,
          _count: {
            select: { videos: true },
          },
        },
      },
    },
  });

  if (!user) throw new NotFoundError("User not found");

  const latestSub =
    user.parentProfile?.subscriptions?.find(
      (sub) => sub.status === "ACTIVE" && new Date(sub.endDate) > new Date(),
    ) || user.parentProfile?.subscriptions?.[0];
  const now = new Date();
  const isSubActive = latestSub?.status === "ACTIVE" && new Date(latestSub.endDate) > now;

  return {
    ...user,
    hasParentPin: Boolean(user.parentProfile?.parentPinHash),
    parentProfile: user.parentProfile
      ? {
          ...user.parentProfile,
          parentPinHash: undefined,
        }
      : null,
    activeSubscription: latestSub
      ? {
          ...latestSub,
          isActive: isSubActive,
          daysRemaining: Math.max(
            0,
            Math.ceil((new Date(latestSub.endDate).getTime() - now.getTime()) / (1000 * 60 * 60 * 24)),
          ),
        }
      : null,
  };
}

export async function updateUserStatus(
  id: string,
  data: UpdateUserStatusInput,
  adminId?: string,
  ipAddress?: string,
) {
  const user = await prisma.user.findUnique({ where: { id } });
  if (!user) throw new NotFoundError("User not found");

  const updated = await prisma.user.update({
    where: { id },
    data: { status: data.status },
    select: {
      id: true,
      email: true,
      phone: true,
      role: true,
      status: true,
      updatedAt: true,
    },
  });

  if (data.status === "SUSPENDED" || data.status === "DEACTIVATED") {
    await prisma.refreshToken.updateMany({
      where: { userId: id, revokedAt: null },
      data: { revokedAt: new Date() },
    });
  }

  if (adminId) {
    await logAdminAction({
      adminId,
      action: "USER_STATUS_UPDATED",
      targetType: "User",
      targetId: id,
      details: {
        previousStatus: user.status,
        newStatus: data.status,
      },
      ipAddress,
    });
  }

  return updated;
}

export async function listCreators(filter: CreatorListFilter) {
  const page = filter.page && filter.page > 0 ? filter.page : 1;
  const limit = filter.limit && filter.limit > 0 ? filter.limit : 10;
  const skip = (page - 1) * limit;

  const whereClause: Record<string, unknown> = {};

  if (filter.status) {
    whereClause.status = filter.status;
  }

  if (filter.search) {
    whereClause.OR = [
      { displayName: { contains: filter.search, mode: "insensitive" } },
      { bio: { contains: filter.search, mode: "insensitive" } },
      {
        user: {
          OR: [
            { email: { contains: filter.search, mode: "insensitive" } },
            { phone: { contains: filter.search, mode: "insensitive" } },
          ],
        },
      },
    ];
  }

  const [total, creators] = await Promise.all([
    prisma.creatorProfile.count({ where: whereClause }),
    prisma.creatorProfile.findMany({
      where: whereClause,
      skip,
      take: limit,
      orderBy: { createdAt: "desc" },
      select: {
        id: true,
        userId: true,
        displayName: true,
        bio: true,
        country: true,
        status: true,
        paymentPref: true,
        paymentAccount: true,
        paymentPhone: true,
        paymentName: true,
        createdAt: true,
        updatedAt: true,
        _count: {
          select: { videos: true, documents: true },
        },
        documents: {
          orderBy: { createdAt: "desc" },
          select: {
            id: true,
            documentType: true,
            fileUrl: true,
            status: true,
            rejectionReason: true,
            createdAt: true,
          },
        },
        user: {
          select: {
            id: true,
            email: true,
            phone: true,
            status: true,
          },
        },
      },
    }),
  ]);

  return {
    creators,
    pagination: {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
    },
  };
}

export async function getCreatorById(id: string) {
  const creator = await prisma.creatorProfile.findUnique({
    where: { id },
    include: {
      user: {
        select: {
          id: true,
          email: true,
          phone: true,
          status: true,
          role: true,
          createdAt: true,
        },
      },
      videos: {
        orderBy: { createdAt: "desc" },
        take: 20,
        select: {
          id: true,
          title: true,
          status: true,
          thumbnailUrl: true,
          videoType: true,
          ageBand: true,
          durationSec: true,
          publishedAt: true,
          createdAt: true,
        },
      },
      _count: {
        select: { videos: true },
      },
      documents: {
        orderBy: { createdAt: "desc" },
      },
    },
  });

  if (!creator) throw new NotFoundError("Creator profile not found");
  const [monetization, withdrawals] = await Promise.all([
    getCreatorMonetizationSummary(creator.id),
    prisma.creatorWithdrawal.findMany({
      where: { creatorId: creator.id },
      orderBy: { createdAt: "desc" },
      take: 20,
    }),
  ]);
  return {
    ...creator,
    monetization,
    withdrawals: withdrawals.map((w) => ({
      ...w,
      amount: Number(w.amount),
    })),
  };
}

export async function approveCreator(
  creatorId: string,
  adminId?: string,
  ipAddress?: string,
) {
  const creator = await prisma.creatorProfile.findUnique({
    where: { id: creatorId },
    include: { user: true },
  });

  if (!creator) throw new NotFoundError("Creator profile not found");

  const [updatedCreator] = await prisma.$transaction([
    prisma.creatorProfile.update({
      where: { id: creatorId },
      data: { status: "APPROVED" },
    }),
    prisma.user.update({
      where: { id: creator.userId },
      data: { status: "ACTIVE" },
    }),
    prisma.creatorDocument.updateMany({
      where: { creatorId, status: DocumentStatus.PENDING },
      data: {
        status: DocumentStatus.VERIFIED,
        reviewedBy: adminId || "ADMIN",
        reviewedAt: new Date(),
      },
    }),
    ...(adminId
      ? [
          prisma.auditLog.create({
            data: {
              adminId,
              action: "CREATOR_KYC_APPROVED",
              targetType: "CreatorProfile",
              targetId: creatorId,
              details: {
                creatorName: creator.displayName,
                approvedAt: new Date().toISOString(),
              },
              ipAddress: ipAddress || null,
            },
          }),
        ]
      : []),
  ]);

  await notifyUser(creator.userId, {
    title: "Creator Account Verified!",
    message: `Congratulations ${creator.displayName}! Your creator identity has been verified by Ethio Kids Admin.`,
    type: "CREATOR_VERIFIED",
    entityType: "CreatorProfile",
    entityId: creatorId,
  });

  return updatedCreator;
}

export async function rejectCreator(
  creatorId: string,
  data: RejectCreatorInput,
  adminId?: string,
  ipAddress?: string,
) {
  const creator = await prisma.creatorProfile.findUnique({
    where: { id: creatorId },
  });

  if (!creator) throw new NotFoundError("Creator profile not found");

  const [updatedCreator] = await prisma.$transaction([
    prisma.creatorProfile.update({
      where: { id: creatorId },
      data: { status: "REJECTED" },
    }),
    prisma.creatorDocument.updateMany({
      where: { creatorId, status: DocumentStatus.PENDING },
      data: {
        status: DocumentStatus.REJECTED,
        rejectionReason: data.reason,
        reviewedBy: adminId || "ADMIN",
        reviewedAt: new Date(),
      },
    }),
    ...(adminId
      ? [
          prisma.auditLog.create({
            data: {
              adminId,
              action: "CREATOR_KYC_REJECTED",
              targetType: "CreatorProfile",
              targetId: creatorId,
              details: {
                creatorName: creator.displayName,
                reason: data.reason,
                rejectedAt: new Date().toISOString(),
              },
              ipAddress: ipAddress || null,
            },
          }),
        ]
      : []),
  ]);

  await notifyUser(creator.userId, {
    title: "Verification Update Needed",
    message: `Your creator verification was rejected: ${data.reason}`,
    type: "CREATOR_REJECTED",
    entityType: "CreatorProfile",
    entityId: creatorId,
  });

  return updatedCreator;
}

export async function listCreatorVerifications(query: { status?: string }) {
  const whereClause: any = {};
  if (query.status && query.status !== "ALL") {
    whereClause.status = query.status;
  } else {
    whereClause.status = { in: ["PENDING_REVIEW", "REJECTED", "APPROVED"] };
  }

  const creators = await prisma.creatorProfile.findMany({
    where: whereClause,
    include: {
      user: {
        select: { id: true, email: true, phone: true },
      },
      documents: {
        orderBy: { createdAt: "desc" },
      },
    },
    orderBy: { updatedAt: "desc" },
  });

  return creators;
}

function resolveAdminVideoUrls(v: {
  id: string;
  originalStorageKey?: string | null;
  hlsMasterKey?: string | null;
  thumbnailUrl?: string | null;
}) {
  const cdnBase = (
    env.CDN_BASE_URL ||
    "https://pub-869d259e83de464188abb755e4c8eeef.r2.dev"
  ).replace(/\/$/, "");

  let playbackUrl = "";
  if (
    v.originalStorageKey?.startsWith("http://") ||
    v.originalStorageKey?.startsWith("https://")
  ) {
    playbackUrl = v.originalStorageKey;
  } else if (v.originalStorageKey) {
    playbackUrl = `${cdnBase}/${v.originalStorageKey.replace(/^\//, "")}`;
  } else if (
    v.hlsMasterKey?.startsWith("http://") ||
    v.hlsMasterKey?.startsWith("https://")
  ) {
    playbackUrl = v.hlsMasterKey;
  } else if (v.hlsMasterKey) {
    playbackUrl = `${cdnBase}/${v.hlsMasterKey.replace(/^\//, "")}`;
  } else {
    playbackUrl = `${env.APP_BASE_URL.replace(/\/$/, "")}/api/v1/videos/${v.id}/stream`;
  }

  let thumbnailUrl = v.thumbnailUrl;
  if (
    thumbnailUrl &&
    thumbnailUrl.startsWith("http") &&
    !thumbnailUrl.includes("localhost") &&
    !thumbnailUrl.includes("127.0.0.1")
  ) {
    // Keep direct URL
  } else if (thumbnailUrl && !thumbnailUrl.startsWith("http")) {
    thumbnailUrl = `${cdnBase}/${thumbnailUrl.replace(/^\//, "")}`;
  } else if (!thumbnailUrl) {
    thumbnailUrl = `${env.APP_BASE_URL.replace(/\/$/, "")}/api/v1/videos/${v.id}/thumbnail`;
  }

  return { playbackUrl, thumbnailUrl };
}

export async function listVideos(query: {
  status?: string;
  search?: string;
  page?: number;
  limit?: number;
}) {
  const page = query.page && Number(query.page) > 0 ? Number(query.page) : 1;
  const limit = query.limit && Number(query.limit) > 0 ? Number(query.limit) : 20;
  const skip = (page - 1) * limit;

  const whereClause: any = {};
  if (query.status && query.status !== "ALL") {
    whereClause.status = query.status;
  }
  if (query.search) {
    whereClause.OR = [
      { title: { contains: query.search, mode: "insensitive" } },
      { description: { contains: query.search, mode: "insensitive" } },
    ];
  }

  const [total, videos] = await Promise.all([
    prisma.video.count({ where: whereClause }),
    prisma.video.findMany({
      where: whereClause,
      skip,
      take: limit,
      orderBy: { createdAt: "desc" },
      include: {
        creator: {
          select: {
            id: true,
            displayName: true,
            bio: true,
            status: true,
            user: {
              select: {
                email: true,
                phone: true,
              },
            },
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
            watchHistory: true,
            favorites: true,
            reports: true,
          },
        },
      },
    }),
  ]);

  const videoIds = videos.map((v) => v.id);
  const watchAggs = await prisma.watchHistory.groupBy({
    by: ["videoId"],
    where: { videoId: { in: videoIds } },
    _sum: { totalWatchSec: true, progressSec: true },
  });
  const watchMap = new Map<string, number>();
  for (const agg of watchAggs) {
    const sec = Math.max(
      agg._sum.totalWatchSec || 0,
      agg._sum.progressSec || 0,
    );
    watchMap.set(agg.videoId, sec);
  }

  const videosWithPlayback = await Promise.all(
    videos.map(async (v) => {
      const { playbackUrl, thumbnailUrl } = resolveAdminVideoUrls(v);

      const watchSec = watchMap.get(v.id) || 0;
      const viewsCount = v._count?.watchHistory || 0;
      const likesCount = v._count?.favorites || 0;
      const reportsCount = v._count?.reports || 0;
      const totalWatchMinutes = Math.round(watchSec / 60);
      const totalWatchHours = Number((watchSec / 3600).toFixed(1));

      return {
        ...v,
        playbackUrl,
        thumbnailUrl,
        viewsCount,
        likesCount,
        reportsCount,
        totalWatchSeconds: watchSec,
        totalWatchMinutes,
        totalWatchHours,
        durationSeconds: v.durationSec || 0,
      };
    }),
  );

  return {
    videos: videosWithPlayback,
    pagination: {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
    },
  };
}

export async function getVideoById(videoId: string) {
  const video = await prisma.video.findUnique({
    where: { id: videoId },
    include: {
      creator: {
        select: {
          id: true,
          displayName: true,
          bio: true,
          country: true,
          status: true,
          user: {
            select: {
              email: true,
              phone: true,
            },
          },
        },
      },
      category: {
        select: {
          id: true,
          name: true,
          slug: true,
        },
      },
      assets: true,
    },
  });

  if (!video) throw new NotFoundError("Video not found");

  const { playbackUrl, thumbnailUrl } = resolveAdminVideoUrls(video);

  return {
    ...video,
    playbackUrl,
    thumbnailUrl,
  };
}

export async function approveVideo(
  videoId: string,
  adminId?: string,
  ipAddress?: string,
) {
  const video = await prisma.video.findUnique({ where: { id: videoId } });
  if (!video) throw new NotFoundError("Video not found");

  let durationSec = video.durationSec;
  if ((!durationSec || durationSec <= 0) && video.originalStorageKey) {
    try {
      const exists = await checkObjectExists(video.originalStorageKey);
      if (exists) {
        const tmpPath = path.join(os.tmpdir(), `probe-${videoId}.mp4`);
        await downloadFile(video.originalStorageKey, tmpPath);
        const probe = await probeVideo(tmpPath);
        if (probe.durationSec > 0) {
          durationSec = probe.durationSec;
        }
        if (fs.existsSync(tmpPath)) {
          fs.unlinkSync(tmpPath);
        }
      }
    } catch (_) {
      // non-blocking
    }
  }

  // Fallback to sensible duration if probe was unavailable (e.g. serverless without ffprobe)
  if (!durationSec || durationSec <= 0) {
    durationSec = 169; // 02:49 default
  }

  let categoryId = video.categoryId;
  if (!categoryId) {
    const defaultCat = await prisma.category.findFirst({
      orderBy: { displayOrder: "asc" },
    });
    if (defaultCat) categoryId = defaultCat.id;
  }

  const updated = await prisma.video.update({
    where: { id: videoId },
    data: {
      status: "PUBLISHED",
      durationSec,
      ...(categoryId ? { categoryId } : {}),
      rejectionReason: null,
      publishedAt: new Date(),
    },
  });

  if (adminId) {
    await logAdminAction({
      adminId,
      action: "VIDEO_APPROVED",
      targetType: "Video",
      targetId: videoId,
      details: {
        title: video.title,
        creatorId: video.creatorId,
        durationSec,
      },
      ipAddress,
    });
  }

  const creatorProfile = await prisma.creatorProfile.findUnique({
    where: { id: video.creatorId },
    select: { userId: true },
  });
  if (creatorProfile) {
    await notifyUser(creatorProfile.userId, {
      title: "Video Approved & Published",
      message: `Your video "${video.title}" has been approved and is now live on Ethio Kids!`,
      type: "VIDEO_APPROVED",
      entityType: "Video",
      entityId: videoId,
    });
  }

  return updated;
}

export async function rejectVideo(
  videoId: string,
  reason?: string,
  adminId?: string,
  ipAddress?: string,
) {
  const video = await prisma.video.findUnique({ where: { id: videoId } });
  if (!video) throw new NotFoundError("Video not found");

  const rejectionReason = reason || "Does not comply with Ethio Kids child safety guidelines";

  const updated = await prisma.video.update({
    where: { id: videoId },
    data: {
      status: "REJECTED",
      rejectionReason,
    },
  });

  if (adminId) {
    await logAdminAction({
      adminId,
      action: "VIDEO_REJECTED",
      targetType: "Video",
      targetId: videoId,
      details: {
        title: video.title,
        creatorId: video.creatorId,
        rejectionReason,
      },
      ipAddress,
    });
  }

  const creatorProfile = await prisma.creatorProfile.findUnique({
    where: { id: video.creatorId },
    select: { userId: true },
  });
  if (creatorProfile) {
    await notifyUser(creatorProfile.userId, {
      title: "Video Review Update",
      message: `Your video "${video.title}" was rejected: ${rejectionReason}`,
      type: "VIDEO_REJECTED",
      entityType: "Video",
      entityId: videoId,
    });
  }

  return updated;
}

// Category Management
export async function listCategories() {
  return prisma.category.findMany({
    orderBy: [{ displayOrder: "asc" }, { name: "asc" }],
    include: {
      _count: {
        select: { videos: true },
      },
    },
  });
}

export async function createCategory(
  data: {
    name: string;
    slug?: string;
    description?: string;
    ageEligibility?: "TODDLER" | "PRESCHOOL" | "SCHOOL_AGE" | "PRE_TEEN";
    iconUrl?: string;
    thumbnailUrl?: string;
    displayOrder?: number;
    isActive?: boolean;
  },
  adminId?: string,
  ipAddress?: string,
) {
  const slug =
    data.slug?.trim().toLowerCase().replace(/[^a-z0-9]+/g, "-") ||
    data.name.trim().toLowerCase().replace(/[^a-z0-9]+/g, "-") ||
    `category-${Date.now()}`;

  const created = await prisma.category.create({
    data: {
      name: data.name,
      slug,
      description: data.description,
      ageEligibility: data.ageEligibility || "TODDLER",
      iconUrl: data.iconUrl,
      thumbnailUrl: data.thumbnailUrl,
      displayOrder: data.displayOrder ?? 0,
      isActive: data.isActive ?? true,
    },
  });

  if (adminId) {
    await logAdminAction({
      adminId,
      action: "CATEGORY_CREATED",
      targetType: "Category",
      targetId: created.id,
      details: {
        name: created.name,
        slug: created.slug,
      },
      ipAddress,
    });
  }

  return created;
}

export async function updateCategory(
  id: string,
  data: {
    name?: string;
    slug?: string;
    description?: string;
    ageEligibility?: "TODDLER" | "PRESCHOOL" | "SCHOOL_AGE" | "PRE_TEEN";
    iconUrl?: string;
    thumbnailUrl?: string;
    displayOrder?: number;
    isActive?: boolean;
  },
  adminId?: string,
  ipAddress?: string,
) {
  const cat = await prisma.category.findUnique({ where: { id } });
  if (!cat) throw new NotFoundError("Category not found");

  const updated = await prisma.category.update({
    where: { id },
    data,
  });

  if (adminId) {
    await logAdminAction({
      adminId,
      action: "CATEGORY_UPDATED",
      targetType: "Category",
      targetId: id,
      details: data,
      ipAddress,
    });
  }

  return updated;
}

export async function deleteCategory(
  id: string,
  adminId?: string,
  ipAddress?: string,
) {
  const cat = await prisma.category.findUnique({ where: { id } });
  if (!cat) throw new NotFoundError("Category not found");

  await prisma.video.updateMany({
    where: { categoryId: id },
    data: { categoryId: null },
  });

  const deleted = await prisma.category.delete({ where: { id } });

  if (adminId) {
    await logAdminAction({
      adminId,
      action: "CATEGORY_DELETED",
      targetType: "Category",
      targetId: id,
      details: { name: cat.name },
      ipAddress,
    });
  }

  return deleted;
}

export async function listPublicCategories() {
  return prisma.category.findMany({
    where: { isActive: true },
    orderBy: [{ displayOrder: "asc" }, { name: "asc" }],
    select: {
      id: true,
      name: true,
      slug: true,
      description: true,
      iconUrl: true,
      thumbnailUrl: true,
      ageEligibility: true,
      _count: {
        select: {
          videos: {
            where: { status: "PUBLISHED" },
          },
        },
      },
    },
  });
}

export async function getVideoReports(query: {
  page?: number;
  limit?: number;
  status?: ReportStatus;
}) {
  const page = Number(query.page) || 1;
  const limit = Number(query.limit) || 20;
  const skip = (page - 1) * limit;

  const where: any = {};
  if (query.status) {
    where.status = query.status;
  }

  const [total, reports] = await Promise.all([
    prisma.videoReport.count({ where }),
    prisma.videoReport.findMany({
      where,
      skip,
      take: limit,
      orderBy: { createdAt: "desc" },
      include: {
        video: {
          select: {
            id: true,
            title: true,
            thumbnailUrl: true,
            status: true,
            creator: { select: { displayName: true } },
          },
        },
        user: { select: { id: true, email: true, role: true } },
        child: { select: { id: true, nickname: true, ageBand: true } },
      },
    }),
  ]);

  return {
    reports,
    pagination: {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
    },
  };
}

export async function resolveVideoReport(
  reportId: string,
  data: {
    status: "RESOLVED" | "DISMISSED" | "REVIEWED";
    adminNotes?: string;
  },
  adminId?: string,
  ipAddress?: string,
) {
  const report = await prisma.videoReport.findUnique({
    where: { id: reportId },
  });
  if (!report) throw new NotFoundError("Report not found");

  const updated = await prisma.videoReport.update({
    where: { id: reportId },
    data: {
      status: data.status,
      adminNotes: data.adminNotes || null,
      resolvedAt: new Date(),
    },
  });

  if (adminId) {
    await logAdminAction({
      adminId,
      action: "REPORT_RESOLVED",
      targetType: "VideoReport",
      targetId: reportId,
      details: {
        status: data.status,
        adminNotes: data.adminNotes,
        videoId: report.videoId,
      },
      ipAddress,
    });
  }

  return updated;
}

export async function updateCreator(
  id: string,
  data: {
    displayName?: string;
    bio?: string | null;
    country?: string;
    status?: any;
    paymentPref?: string;
    paymentAccount?: string | null;
    paymentPhone?: string | null;
    paymentName?: string | null;
  },
) {
  const creator = await prisma.creatorProfile.findUnique({ where: { id } });
  if (!creator) throw new NotFoundError("Creator profile not found");

  const updatePayload: Record<string, any> = {};
  if (data.displayName !== undefined && data.displayName.trim().length > 0) {
    updatePayload.displayName = data.displayName.trim();
  }
  if (data.bio !== undefined) {
    updatePayload.bio = data.bio && data.bio.trim().length > 0 ? data.bio.trim() : null;
  }
  if (data.country !== undefined) {
    updatePayload.country = data.country;
  }
  if (
    data.status !== undefined &&
    ["PENDING_REVIEW", "APPROVED", "REJECTED", "SUSPENDED"].includes(data.status)
  ) {
    updatePayload.status = data.status;
  }
  if (data.paymentPref !== undefined) {
    const upper = String(data.paymentPref).toUpperCase();
    updatePayload.paymentPref =
      upper === "CBE" || upper === "CBE_BIRR" ? "CBE_BIRR" : "TELEBIRR";
  }
  if (data.paymentAccount !== undefined) {
    updatePayload.paymentAccount = data.paymentAccount?.trim() || null;
  }
  if (data.paymentPhone !== undefined) {
    updatePayload.paymentPhone = data.paymentPhone?.trim() || null;
  }
  if (data.paymentName !== undefined) {
    updatePayload.paymentName = data.paymentName?.trim() || null;
  }

  return prisma.creatorProfile.update({
    where: { id },
    data: updatePayload,
  });
}

export async function updateUser(
  id: string,
  data: {
    role?: any;
    status?: any;
    phone?: string;
    fullName?: string;
  },
  adminId?: string,
  ipAddress?: string,
) {
  const user = await prisma.user.findUnique({ where: { id } });
  if (!user) throw new NotFoundError("User not found");

  const { fullName, ...userData } = data;

  const updatedUser = await prisma.user.update({
    where: { id },
    data: userData,
  });

  if (fullName !== undefined) {
    await prisma.parentProfile.updateMany({
      where: { userId: id },
      data: { fullName },
    });
  }

  if (adminId) {
    await logAdminAction({
      adminId,
      action: "USER_UPDATED",
      targetType: "User",
      targetId: id,
      details: data,
      ipAddress,
    });
  }

  return updatedUser;
}

export async function updateVideo(
  id: string,
  data: {
    title?: string;
    description?: string;
    ageBand?: any;
    categoryId?: string;
    status?: any;
  },
  adminId?: string,
  ipAddress?: string,
) {
  const video = await prisma.video.findUnique({ where: { id } });
  if (!video) throw new NotFoundError("Video not found");

  const updated = await prisma.video.update({
    where: { id },
    data,
  });

  if (adminId) {
    await logAdminAction({
      adminId,
      action: "VIDEO_UPDATED",
      targetType: "Video",
      targetId: id,
      details: data,
      ipAddress,
    });
  }

  return updated;
}

export async function listSubscriptionPlans() {
  const plans = await prisma.subscriptionPlan.findMany({
    where: {
      slug: { not: "free" },
      priceEtb: { gt: 0 },
    },
    orderBy: { priceEtb: "asc" },
  });

  return plans.map((p) => ({
    ...p,
    priceEtb: Number(p.priceEtb),
    priceUsd: p.priceUsd ? Number(p.priceUsd) : null,
  }));
}

export async function updateSubscriptionPlan(
  id: string,
  data: {
    name?: string;
    description?: string;
    priceEtb?: number;
    priceUsd?: number;
    trialDays?: number;
    maxDevices?: number;
    maxChildren?: number;
    isActive?: boolean;
    features?: string[];
  },
  adminId?: string,
  ipAddress?: string,
) {
  const plan = await prisma.subscriptionPlan.findUnique({ where: { id } });
  if (!plan) throw new NotFoundError("Subscription plan not found");

  const updated = await prisma.subscriptionPlan.update({
    where: { id },
    data: {
      ...(data.name !== undefined && { name: data.name }),
      ...(data.description !== undefined && { description: data.description }),
      ...(data.priceEtb !== undefined && { priceEtb: Number(data.priceEtb) }),
      ...(data.priceUsd !== undefined && { priceUsd: Number(data.priceUsd) }),
      ...(data.trialDays !== undefined && { trialDays: Number(data.trialDays) }),
      ...(data.maxDevices !== undefined && { maxDevices: Number(data.maxDevices) }),
      ...(data.maxChildren !== undefined && { maxChildren: Number(data.maxChildren) }),
      ...(data.isActive !== undefined && { isActive: Boolean(data.isActive) }),
      ...(data.features !== undefined && { features: data.features }),
    },
  });

  if (adminId) {
    await logAdminAction({
      adminId,
      action: "SUBSCRIPTION_PLAN_UPDATED",
      targetType: "SubscriptionPlan",
      targetId: id,
      details: {
        planSlug: plan.slug,
        changes: data,
      },
      ipAddress,
    });
  }

  return {
    ...updated,
    priceEtb: Number(updated.priceEtb),
    priceUsd: updated.priceUsd ? Number(updated.priceUsd) : null,
  };
}

const DAY_IN_MS = 24 * 60 * 60 * 1000;

function getPlanDurationMs(plan: { interval: string }) {
  if (plan.interval === "QUARTERLY") return 90 * DAY_IN_MS;
  if (plan.interval === "ANNUAL") return 365 * DAY_IN_MS;
  return 30 * DAY_IN_MS;
}

function serializeAdminSubscription(subscription: any, now: Date = new Date()) {
  return {
    ...subscription,
    plan: subscription.plan
      ? {
          ...subscription.plan,
          priceEtb: Number(subscription.plan.priceEtb),
          priceUsd:
            subscription.plan.priceUsd !== null &&
            subscription.plan.priceUsd !== undefined
              ? Number(subscription.plan.priceUsd)
              : null,
        }
      : subscription.plan,
    isActive:
      subscription.status === "ACTIVE" &&
      new Date(subscription.endDate) > now,
    daysRemaining: Math.max(
      0,
      Math.ceil(
        (new Date(subscription.endDate).getTime() - now.getTime()) / DAY_IN_MS,
      ),
    ),
  };
}

async function getParentProfileIdForUser(userId: string) {
  const user = await prisma.user.findUnique({
    where: { id: userId },
    select: {
      id: true,
      parentProfile: { select: { id: true } },
    },
  });

  if (!user) throw new NotFoundError("User not found");
  if (!user.parentProfile) {
    throw new BadRequestError(
      "Subscriptions can only be managed for parent accounts",
    );
  }

  return user.parentProfile.id;
}

export async function grantUserSubscription(
  userId: string,
  data: GrantSubscriptionInput,
  adminId?: string,
  ipAddress?: string,
) {
  const parentId = await getParentProfileIdForUser(userId);

  const plan = await prisma.subscriptionPlan.findUnique({
    where: { id: data.planId },
  });

  if (
    !plan ||
    !plan.isActive ||
    plan.slug === "free" ||
    Number(plan.priceEtb) <= 0
  ) {
    throw new BadRequestError("Selected subscription plan is not available");
  }

  const now = new Date();
  const durationMs =
    data.durationDays && data.durationDays > 0
      ? data.durationDays * DAY_IN_MS
      : getPlanDurationMs(plan);

  const existingActive = await prisma.subscription.findFirst({
    where: {
      parentId,
      status: "ACTIVE",
      endDate: { gt: now },
    },
    orderBy: { endDate: "desc" },
  });

  // Extend the current subscription when it is the same plan, otherwise start
  // a fresh one and retire the previous active subscription so a parent never
  // holds two active passes at once.
  const isExtension =
    Boolean(existingActive) &&
    existingActive!.planId === plan.id &&
    data.extendExisting !== false;

  let subscription: any;

  if (isExtension && existingActive) {
    // Retire any other active pass so only one remains.
    await prisma.subscription.updateMany({
      where: {
        parentId,
        status: "ACTIVE",
        id: { not: existingActive.id },
      },
      data: {
        status: "CANCELLED",
        autoRenew: false,
        cancelledAt: now,
        endDate: now,
      },
    });

    subscription = await prisma.subscription.update({
      where: { id: existingActive.id },
      data: {
        status: "ACTIVE",
        planId: plan.id,
        endDate: new Date(existingActive.endDate.getTime() + durationMs),
        cancelledAt: null,
      },
      include: { plan: true },
    });
  } else {
    await prisma.subscription.updateMany({
      where: { parentId, status: "ACTIVE" },
      data: {
        status: "CANCELLED",
        autoRenew: false,
        cancelledAt: now,
        endDate: now,
      },
    });

    subscription = await prisma.subscription.create({
      data: {
        parentId,
        planId: plan.id,
        status: "ACTIVE",
        startDate: now,
        endDate: new Date(now.getTime() + durationMs),
        autoRenew: false,
      },
      include: { plan: true },
    });
  }

  if (adminId) {
    await logAdminAction({
      adminId,
      action: "SUBSCRIPTION_GRANTED",
      targetType: "Subscription",
      targetId: subscription.id,
      details: {
        userId,
        parentId,
        planId: plan.id,
        planName: plan.name,
        planInterval: plan.interval,
        mode: isExtension ? "EXTENDED" : "CREATED",
        durationDays: Math.round(durationMs / DAY_IN_MS),
        startDate: subscription.startDate,
        endDate: subscription.endDate,
        replacedSubscriptionId: isExtension ? null : existingActive?.id ?? null,
        reason: data.reason ?? null,
      },
      ipAddress,
    });
  }

  if (data.notify !== false) {
    await notifyUser(userId, {
      title: isExtension ? "Subscription extended" : "Subscription activated",
      message: `Your ${plan.name} subscription is active until ${subscription.endDate.toLocaleDateString("en-GB", {
        day: "numeric",
        month: "short",
        year: "numeric",
      })}.`,
      type: "SUBSCRIPTION",
      entityType: "Subscription",
      entityId: subscription.id,
    });
  }

  return serializeAdminSubscription(subscription, now);
}

export async function revokeUserSubscription(
  userId: string,
  data: RevokeSubscriptionInput = {},
  adminId?: string,
  ipAddress?: string,
) {
  const parentId = await getParentProfileIdForUser(userId);

  const now = new Date();
  const subscription = data.subscriptionId
    ? await prisma.subscription.findFirst({
        where: { id: data.subscriptionId, parentId },
        include: { plan: true },
      })
    : await prisma.subscription.findFirst({
        where: {
          parentId,
          status: "ACTIVE",
          endDate: { gt: now },
        },
        orderBy: { endDate: "desc" },
        include: { plan: true },
      });

  if (!subscription) {
    throw new NotFoundError("No active subscription found for this user");
  }

  if (
    subscription.status !== "ACTIVE" ||
    new Date(subscription.endDate) <= now
  ) {
    throw new BadRequestError("This subscription is no longer active");
  }

  // Immediate revoke removes access now; otherwise access runs to endDate and
  // only auto-renew is switched off.
  const immediate = data.immediate !== false;

  const updated = await prisma.subscription.update({
    where: { id: subscription.id },
    data: immediate
      ? {
          status: "CANCELLED",
          endDate: now,
          cancelledAt: now,
          autoRenew: false,
        }
      : {
          cancelledAt: now,
          autoRenew: false,
        },
    include: { plan: true },
  });

  if (adminId) {
    await logAdminAction({
      adminId,
      action: "SUBSCRIPTION_REVOKED",
      targetType: "Subscription",
      targetId: subscription.id,
      details: {
        userId,
        parentId,
        planId: subscription.planId,
        planName: subscription.plan.name,
        immediate,
        previousEndDate: subscription.endDate,
        newEndDate: updated.endDate,
        reason: data.reason ?? null,
      },
      ipAddress,
    });
  }

  if (data.notify !== false) {
    await notifyUser(userId, {
      title: immediate ? "Subscription revoked" : "Subscription cancellation scheduled",
      message: immediate
        ? `Your ${subscription.plan.name} subscription has been revoked by support.`
        : `Your ${subscription.plan.name} subscription will end on ${subscription.endDate.toLocaleDateString("en-GB", {
            day: "numeric",
            month: "short",
            year: "numeric",
          })}. Auto-renew has been disabled.`,
      type: "SUBSCRIPTION",
      entityType: "Subscription",
      entityId: subscription.id,
    });
  }

  return serializeAdminSubscription(updated, now);
}

export async function listPaymentReceipts(query?: {
  status?: string;
  provider?: string;
  page?: number;
  limit?: number;
}) {
  const page = Math.max(1, Number(query?.page) || 1);
  const limit = Math.min(100, Math.max(1, Number(query?.limit) || 50));
  const skip = (page - 1) * limit;

  const where: any = {
    OR: [
      { reference: { startsWith: "ETK-LNK" } },
      { reference: { startsWith: "ETK-INT" } },
    ],
  };
  if (query?.status && query.status !== "ALL") {
    where.status = query.status;
  }
  if (query?.provider && query.provider !== "ALL") {
    where.provider = query.provider;
  } else {
    where.provider = { in: ["TELEBIRR", "CBE_BIRR", "INTERNATIONAL"] };
  }

  const [transactions, total] = await Promise.all([
    prisma.paymentTransaction.findMany({
      where,
      skip,
      take: limit,
      orderBy: { createdAt: "desc" },
      include: {
        parent: {
          select: {
            id: true,
            fullName: true,
            user: {
              select: {
                id: true,
                email: true,
                phone: true,
              },
            },
          },
        },
        subscription: {
          include: {
            plan: {
              select: {
                id: true,
                name: true,
                interval: true,
              },
            },
          },
        },
      },
    }),
    prisma.paymentTransaction.count({ where }),
  ]);

  const baseUrl = env.APP_BASE_URL.replace(/\/$/, "");
  const items = transactions
    .map((txn) => {
      const raw = (txn.rawPayload as Record<string, any> | null) || {};
      const receiptImageUrl =
        (typeof raw.receiptDataUrl === "string" && raw.receiptDataUrl) ||
        (typeof raw.receiptStorageKey === "string" &&
          raw.receiptStorageKey &&
          `${baseUrl}/ethio-kids-media/${raw.receiptStorageKey}`) ||
        (typeof raw.receiptImageUrl === "string" && raw.receiptImageUrl) ||
        null;

      return {
        id: txn.id,
        reference: txn.reference,
        providerTxnId: txn.providerTxnId,
        provider: txn.provider,
        paymentRegion:
          raw.paymentRegion ||
          (txn.provider === "INTERNATIONAL" ? "INTERNATIONAL" : "ETHIOPIA"),
        methodName:
          raw.methodName ||
          (txn.provider === "CBE_BIRR"
            ? "CBE"
            : txn.provider === "INTERNATIONAL"
              ? "International"
              : "Telebirr"),
        amount: Number(txn.amount),
        currency: txn.currency,
        status: txn.status,
        receiptImageUrl,
        receiptSource: raw.receiptSource || null,
        paidAmount: raw.paidAmount ?? null,
        planName: txn.subscription?.plan?.name || raw.planName || raw.planSlug || null,
        planInterval: txn.subscription?.plan?.interval || raw.interval || null,
        failureReason: raw.failureReason || null,
        parentName: txn.parent?.fullName || "Parent",
        parentEmail: txn.parent?.user?.email || null,
        parentPhone: txn.parent?.user?.phone || null,
        createdAt: txn.createdAt,
        completedAt: txn.completedAt,
      };
    })
    .filter((item) => Boolean(item.receiptImageUrl));

  return {
    items,
    meta: {
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit) || 1,
    },
  };
}

export async function approvePaymentReceipt(
  transactionId: string,
  adminId?: string,
  ipAddress?: string,
) {
  const txn = await prisma.paymentTransaction.findUnique({
    where: { id: transactionId },
    include: {
      parent: { select: { id: true, userId: true, fullName: true } },
    },
  });
  if (!txn) throw new NotFoundError("Payment transaction not found");
  if (txn.status === PaymentStatus.COMPLETED && txn.subscriptionId) {
    throw new BadRequestError("This payment receipt is already approved");
  }

  const raw = (txn.rawPayload as Record<string, any> | null) || {};
  let plan = raw.planId
    ? await prisma.subscriptionPlan.findUnique({ where: { id: String(raw.planId) } })
    : null;
  if (!plan && raw.planSlug) {
    plan = await prisma.subscriptionPlan.findUnique({ where: { slug: String(raw.planSlug) } });
  }
  if (!plan) {
    plan = await prisma.subscriptionPlan.findFirst({
      where: { isActive: true, priceEtb: { gt: 0 }, slug: { not: "free" } },
      orderBy: { priceEtb: "asc" },
    });
  }
  if (!plan) {
    throw new NotFoundError("No subscription plan found for receipt approval");
  }

  await prisma.paymentTransaction.update({
    where: { id: txn.id },
    data: {
      status: PaymentStatus.COMPLETED,
      completedAt: new Date(),
      rawPayload: {
        ...raw,
        failureReason: undefined,
        reviewedBy: adminId || null,
        reviewedAt: new Date().toISOString(),
      },
    },
  });

  const activation = await activateSubscriptionForPlan(
    txn.parentId,
    plan,
    txn.id,
    txn.reference,
  );

  if (txn.parent?.userId) {
    await notifyUser(txn.parent.userId, {
      title: "Subscription Activated",
      message: `Your payment receipt (${txn.reference}) has been approved for ${plan.name}.`,
      type: "SUBSCRIPTION_APPROVED",
      entityType: "Subscription",
      entityId: activation.subscriptionId,
    }).catch(() => {});
  }

  if (adminId) {
    await logAdminAction({
      adminId,
      action: "PAYMENT_RECEIPT_APPROVED",
      targetType: "PaymentTransaction",
      targetId: txn.id,
      details: { reference: txn.reference, planId: plan.id },
      ipAddress,
    });
  }

  return activation;
}

export async function rejectPaymentReceipt(
  transactionId: string,
  reason: string,
  adminId?: string,
  ipAddress?: string,
) {
  const txn = await prisma.paymentTransaction.findUnique({
    where: { id: transactionId },
    include: {
      parent: { select: { id: true, userId: true, fullName: true } },
    },
  });
  if (!txn) throw new NotFoundError("Payment transaction not found");
  if (txn.status === PaymentStatus.COMPLETED) {
    throw new BadRequestError("Cannot reject an already verified transaction");
  }

  const cleanReason =
    (reason || "").trim() || "Payment receipt could not be confirmed by admin";
  const raw = (txn.rawPayload as Record<string, any> | null) || {};

  const updated = await prisma.paymentTransaction.update({
    where: { id: txn.id },
    data: {
      status: PaymentStatus.FAILED,
      rawPayload: {
        ...raw,
        failureReason: cleanReason,
        reviewedBy: adminId || null,
        reviewedAt: new Date().toISOString(),
      },
    },
  });

  if (txn.parent?.userId) {
    await notifyUser(txn.parent.userId, {
      title: "Payment Receipt Rejected",
      message: `Your payment receipt (${txn.reference}) was rejected: ${cleanReason}`,
      type: "SUBSCRIPTION_REJECTED",
      entityType: "PaymentTransaction",
      entityId: txn.id,
    }).catch(() => {});
  }

  if (adminId) {
    await logAdminAction({
      adminId,
      action: "PAYMENT_RECEIPT_REJECTED",
      targetType: "PaymentTransaction",
      targetId: txn.id,
      details: { reference: txn.reference, reason: cleanReason },
      ipAddress,
    });
  }

  return updated;
}
