import { prisma } from "../../config/database";
import { NotFoundError, BadRequestError } from "../../errors/app-error";

/**
 * Returns current date and time in Ethiopian timezone (UTC+3 / Africa/Addis_Ababa).
 */
export function getLocalEthiopianDate(date: Date = new Date()): {
  dateStr: string;
  currentMinutes: number;
  timeStr: string;
} {
  const utc = date.getTime() + date.getTimezoneOffset() * 60000;
  const ethiopianDate = new Date(utc + 3 * 3600000);

  const yyyy = ethiopianDate.getFullYear();
  const mm = String(ethiopianDate.getMonth() + 1).padStart(2, "0");
  const dd = String(ethiopianDate.getDate()).padStart(2, "0");
  const dateStr = `${yyyy}-${mm}-${dd}`;

  const hours = ethiopianDate.getHours();
  const minutes = ethiopianDate.getMinutes();
  const timeStr = `${String(hours).padStart(2, "0")}:${String(minutes).padStart(2, "0")}`;
  const currentMinutes = hours * 60 + minutes;

  return { dateStr, currentMinutes, timeStr };
}

/**
 * Checks if the current time falls inside the child's bedtime schedule.
 * Handles overnight schedules (e.g. 20:00 to 06:30) correctly.
 */
export function isBedtimeActive(
  bedtimeStart?: string | null,
  bedtimeEnd?: string | null,
  now: Date = new Date(),
): { isBedtime: boolean; bedtimeStart?: string; bedtimeEnd?: string } {
  if (!bedtimeStart || !bedtimeEnd) {
    return { isBedtime: false };
  }

  const [startH, startM] = bedtimeStart.split(":").map(Number);
  const [endH, endM] = bedtimeEnd.split(":").map(Number);
  if (
    isNaN(startH) ||
    isNaN(startM) ||
    isNaN(endH) ||
    isNaN(endM) ||
    startH < 0 ||
    startH > 23 ||
    endH < 0 ||
    endH > 23
  ) {
    return { isBedtime: false };
  }

  const startTotal = startH * 60 + startM;
  const endTotal = endH * 60 + endM;
  const { currentMinutes } = getLocalEthiopianDate(now);

  let isBedtime = false;
  if (startTotal <= endTotal) {
    // Window within same calendar day (e.g., 13:00 to 15:00)
    isBedtime = currentMinutes >= startTotal && currentMinutes < endTotal;
  } else {
    // Overnight window (e.g., 20:00 to 06:30)
    isBedtime = currentMinutes >= startTotal || currentMinutes < endTotal;
  }

  return { isBedtime, bedtimeStart, bedtimeEnd };
}

/**
 * Records screen time progress in seconds for the given child for today.
 */
export async function recordWatchProgressDelta(
  childId: string,
  deltaSec: number,
): Promise<{
  watchedSecToday: number;
  dailyLimitMin: number | null;
  limitExceeded: boolean;
}> {
  const child = await prisma.childProfile.findUnique({
    where: { id: childId },
    select: { dailyLimitMin: true },
  });
  if (!child) {
    return { watchedSecToday: 0, dailyLimitMin: null, limitExceeded: false };
  }

  const { dateStr } = getLocalEthiopianDate();
  const validDelta = Math.max(0, Math.min(120, Math.floor(deltaSec)));

  const entry = await prisma.childDailyScreenTime.upsert({
    where: {
      childId_date: {
        childId,
        date: dateStr,
      },
    },
    update: {
      watchSec: { increment: validDelta },
    },
    create: {
      childId,
      date: dateStr,
      watchSec: validDelta,
    },
  });

  const limitSec = (child.dailyLimitMin || 0) * 60;
  const limitExceeded = limitSec > 0 && entry.watchSec >= limitSec;

  return {
    watchedSecToday: entry.watchSec,
    dailyLimitMin: child.dailyLimitMin,
    limitExceeded,
  };
}

/**
 * Comprehensive playback eligibility evaluation for a child profile.
 */
export async function evaluateChildPlaybackAccess(
  childId: string,
  videoId?: string,
): Promise<{
  allowed: boolean;
  reason?: "BEDTIME_LOCKOUT" | "DAILY_LIMIT_EXCEEDED" | "CONTENT_BLOCKED" | "PROFILE_INACTIVE";
  message?: string;
  details?: Record<string, any>;
}> {
  const child = await prisma.childProfile.findUnique({
    where: { id: childId },
    select: {
      id: true,
      nickname: true,
      isActive: true,
      dailyLimitMin: true,
      bedtimeStart: true,
      bedtimeEnd: true,
      blockedCategoryIds: true,
      blockedVideoIds: true,
    },
  });

  if (!child || !child.isActive) {
    return {
      allowed: false,
      reason: "PROFILE_INACTIVE",
      message: "Child profile is inactive or not found.",
    };
  }

  // 1. Bedtime schedule evaluation
  const bedtimeCheck = isBedtimeActive(child.bedtimeStart, child.bedtimeEnd);
  if (bedtimeCheck.isBedtime) {
    return {
      allowed: false,
      reason: "BEDTIME_LOCKOUT",
      message: "It's bedtime! Video playback is paused until morning.",
      details: {
        bedtimeStart: child.bedtimeStart,
        bedtimeEnd: child.bedtimeEnd,
        nickname: child.nickname,
      },
    };
  }

  // 2. Daily screen time quota evaluation
  const { dateStr } = getLocalEthiopianDate();
  const todayUsage = await prisma.childDailyScreenTime.findUnique({
    where: {
      childId_date: {
        childId,
        date: dateStr,
      },
    },
  });

  const watchedSec = todayUsage?.watchSec || 0;
  const limitSec = (child.dailyLimitMin || 0) * 60;
  if (limitSec > 0 && watchedSec >= limitSec) {
    return {
      allowed: false,
      reason: "DAILY_LIMIT_EXCEEDED",
      message: "Time's up for today! You have reached your daily screen time limit.",
      details: {
        dailyLimitMin: child.dailyLimitMin,
        watchedMin: Math.floor(watchedSec / 60),
        nickname: child.nickname,
      },
    };
  }

  // 3. Blacklisted video or category evaluation
  if (videoId) {
    if (child.blockedVideoIds && child.blockedVideoIds.includes(videoId)) {
      return {
        allowed: false,
        reason: "CONTENT_BLOCKED",
        message: "This video has been restricted by your parent.",
        details: { videoId },
      };
    }
    const video = await prisma.video.findUnique({
      where: { id: videoId },
      select: { categoryId: true },
    });
    if (
      video?.categoryId &&
      child.blockedCategoryIds &&
      child.blockedCategoryIds.includes(video.categoryId)
    ) {
      return {
        allowed: false,
        reason: "CONTENT_BLOCKED",
        message: "This category has been restricted by your parent.",
        details: { categoryId: video.categoryId },
      };
    }
  }

  return { allowed: true };
}

/**
 * Returns full summary of a child's parental control state for the parent app.
 */
export async function getChildControlsSummary(childId: string) {
  const child = await prisma.childProfile.findUnique({
    where: { id: childId },
    select: {
      id: true,
      nickname: true,
      dailyLimitMin: true,
      bedtimeStart: true,
      bedtimeEnd: true,
      blockedCategoryIds: true,
      blockedVideoIds: true,
    },
  });
  if (!child) throw new NotFoundError("Child profile not found");

  const { dateStr, timeStr } = getLocalEthiopianDate();
  const todayRecord = await prisma.childDailyScreenTime.findUnique({
    where: { childId_date: { childId, date: dateStr } },
  });

  const watchedSecToday = todayRecord?.watchSec || 0;
  const dailyLimitMin = child.dailyLimitMin;
  const limitSec = (dailyLimitMin || 0) * 60;
  const remainingSecToday = limitSec > 0 ? Math.max(0, limitSec - watchedSecToday) : 0;
  const bedtimeStatus = isBedtimeActive(child.bedtimeStart, child.bedtimeEnd);

  return {
    childId: child.id,
    nickname: child.nickname,
    dailyLimitMin,
    watchedSecToday,
    watchedMinToday: Math.floor(watchedSecToday / 60),
    remainingSecToday,
    remainingMinToday: Math.floor(remainingSecToday / 60),
    isDailyLimitExceeded: limitSec > 0 && watchedSecToday >= limitSec,
    bedtimeStart: child.bedtimeStart,
    bedtimeEnd: child.bedtimeEnd,
    isBedtimeNow: bedtimeStatus.isBedtime,
    currentTime: timeStr,
    currentDate: dateStr,
    blockedCategoryIds: child.blockedCategoryIds || [],
    blockedVideoIds: child.blockedVideoIds || [],
  };
}

/**
 * Updates parental control settings (daily limit, bedtime, category/video blacklists).
 */
export async function updateChildControls(
  childId: string,
  data: {
    dailyLimitMin?: number | null;
    bedtimeStart?: string | null;
    bedtimeEnd?: string | null;
    blockedCategoryIds?: string[];
    blockedVideoIds?: string[];
  },
) {
  const child = await prisma.childProfile.findUnique({ where: { id: childId } });
  if (!child) throw new NotFoundError("Child profile not found");

  const updateData: any = {};
  if (data.dailyLimitMin !== undefined) {
    if (data.dailyLimitMin !== null && (data.dailyLimitMin < 0 || data.dailyLimitMin > 720)) {
      throw new BadRequestError("dailyLimitMin must be between 0 and 720 minutes");
    }
    updateData.dailyLimitMin = data.dailyLimitMin === 0 ? null : data.dailyLimitMin;
  }
  if (data.bedtimeStart !== undefined) updateData.bedtimeStart = data.bedtimeStart;
  if (data.bedtimeEnd !== undefined) updateData.bedtimeEnd = data.bedtimeEnd;
  if (data.blockedCategoryIds !== undefined) updateData.blockedCategoryIds = data.blockedCategoryIds;
  if (data.blockedVideoIds !== undefined) updateData.blockedVideoIds = data.blockedVideoIds;

  await prisma.childProfile.update({
    where: { id: childId },
    data: updateData,
  });

  return getChildControlsSummary(childId);
}

/**
 * Grants bonus screen time for today (e.g. +15m or +30m upon parent PIN verification).
 */
export async function grantBonusScreenTime(childId: string, bonusMin: number) {
  const child = await prisma.childProfile.findUnique({ where: { id: childId } });
  if (!child) throw new NotFoundError("Child profile not found");

  const { dateStr } = getLocalEthiopianDate();
  const bonusSec = bonusMin * 60;
  const todayRecord = await prisma.childDailyScreenTime.findUnique({
    where: { childId_date: { childId, date: dateStr } },
  });

  const currentWatchSec = todayRecord?.watchSec || 0;
  const newWatchSec = Math.max(0, currentWatchSec - bonusSec);

  await prisma.childDailyScreenTime.upsert({
    where: { childId_date: { childId, date: dateStr } },
    update: { watchSec: newWatchSec },
    create: { childId, date: dateStr, watchSec: 0 },
  });

  return getChildControlsSummary(childId);
}
