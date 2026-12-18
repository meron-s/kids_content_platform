import {
  isBedtimeActive,
  getLocalEthiopianDate,
  recordWatchProgressDelta,
  evaluateChildPlaybackAccess,
  grantBonusScreenTime,
  getChildControlsSummary,
  updateChildControls,
} from "../modules/parent/parental-control.service";
import { prisma } from "../config/database";

async function runTests() {
  console.log("=== Testing Strict Parental Controls Engine ===");

  // 1. Bedtime Window Calculation Tests
  console.log("\n1. Testing Bedtime calculation...");
  // Test overnight bedtime 20:00 to 07:00
  // Midnight (00:30 UTC+3 = 21:30 UTC previous day)
  const midnightDate = new Date("2026-11-23T21:30:00Z"); // 00:30 in UTC+3
  const isNight = isBedtimeActive("20:00", "07:00", midnightDate);
  console.log("Overnight at 00:30 (expected true):", isNight.isBedtime);
  if (!isNight.isBedtime) throw new Error("Overnight bedtime check failed for 00:30");

  // Afternoon (14:00 in UTC+3 = 11:00 UTC)
  const afternoonDate = new Date("2026-11-23T11:00:00Z"); // 14:00 in UTC+3
  const isDay = isBedtimeActive("20:00", "07:00", afternoonDate);
  console.log("Overnight at 14:00 (expected false):", isDay.isBedtime);
  if (isDay.isBedtime) throw new Error("Overnight bedtime check failed for 14:00");

  // 2. Child Profile Setup for Testing
  console.log("\n2. Fetching test child profile...");
  const child = await prisma.childProfile.findFirst({
    where: { isActive: true },
  });
  if (!child) {
    console.error("No active child found in DB to test with.");
    return;
  }
  console.log(`Testing with child: ${child.nickname} (${child.id})`);

  // Reset controls for predictable test
  await updateChildControls(child.id, {
    dailyLimitMin: 60,
    bedtimeStart: "22:00",
    bedtimeEnd: "06:00",
    blockedCategoryIds: [],
    blockedVideoIds: [],
  });

  // Reset today's watch time
  const { dateStr } = getLocalEthiopianDate();
  await prisma.childDailyScreenTime.deleteMany({
    where: { childId: child.id, date: dateStr },
  });

  // 3. Testing Screen Time Accumulation
  console.log("\n3. Testing Watch Progress Delta...");
  const q1 = await recordWatchProgressDelta(child.id, 15);
  console.log("Recorded 15s delta:", q1);
  if (q1.watchedSecToday !== 15) throw new Error("Watch time delta mismatch");

  const q2 = await recordWatchProgressDelta(child.id, 45);
  console.log("Recorded 45s delta (total 60s):", q2);
  if (q2.watchedSecToday !== 60) throw new Error("Watch time accumulation mismatch");

  // 4. Testing Playback Access Under Limit
  console.log("\n4. Testing evaluateChildPlaybackAccess under limit...");
  const video = await prisma.video.findFirst();
  const access1 = await evaluateChildPlaybackAccess(child.id, video?.id);
  console.log("Access result (under limit):", access1);
  if (!access1.allowed) throw new Error("Access unexpectedly denied under limit");

  // 5. Testing Daily Limit Exceeded Lockout
  console.log("\n5. Testing Daily Limit Exceeded Lockout...");
  // Set watchSec to 3600 (60 mins = limit)
  await prisma.childDailyScreenTime.upsert({
    where: { childId_date: { childId: child.id, date: dateStr } },
    update: { watchSec: 3600 },
    create: { childId: child.id, date: dateStr, watchSec: 3600 },
  });

  const accessOver = await evaluateChildPlaybackAccess(child.id, video?.id);
  console.log("Access result (at limit):", accessOver);
  if (accessOver.allowed || accessOver.reason !== "DAILY_LIMIT_EXCEEDED") {
    throw new Error("Expected DAILY_LIMIT_EXCEEDED lockout");
  }

  // 6. Testing Bonus Screen Time Grant
  console.log("\n6. Testing Granting Bonus Screen Time (+15 mins)...");
  const bonusSummary = await grantBonusScreenTime(child.id, 15);
  console.log("After +15m bonus summary:", {
    watchedMinToday: bonusSummary.watchedMinToday,
    remainingMinToday: bonusSummary.remainingMinToday,
    isDailyLimitExceeded: bonusSummary.isDailyLimitExceeded,
  });
  if (bonusSummary.isDailyLimitExceeded) {
    throw new Error("Bonus minutes failed to lift daily limit lockout");
  }

  const accessAfterBonus = await evaluateChildPlaybackAccess(child.id, video?.id);
  console.log("Access result after bonus:", accessAfterBonus);
  if (!accessAfterBonus.allowed) {
    throw new Error("Playback still denied after granting bonus time");
  }

  // 7. Testing Blacklist Gating
  console.log("\n7. Testing Video Blacklist Gating...");
  if (video) {
    await updateChildControls(child.id, {
      blockedVideoIds: [video.id],
    });
    const accessBlocked = await evaluateChildPlaybackAccess(child.id, video.id);
    console.log("Access result on blacklisted video:", accessBlocked);
    if (accessBlocked.allowed || accessBlocked.reason !== "CONTENT_BLOCKED") {
      throw new Error("Expected CONTENT_BLOCKED lockout");
    }

    // Clear blocked video
    await updateChildControls(child.id, {
      blockedVideoIds: [],
    });
  }

  console.log("\n✔ All Parental Control Engine Tests Passed Successfully! 🚀");
  await prisma.$disconnect();
}

runTests().catch((e) => {
  console.error("❌ Test failed:", e);
  process.exit(1);
});
