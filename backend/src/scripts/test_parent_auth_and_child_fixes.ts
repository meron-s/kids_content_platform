import assert from "node:assert/strict";
import bcrypt from "bcryptjs";
import { registerParentSchema } from "../modules/auth/auth.schema";
import { createChildProfileSchema, updateChildProfileSchema } from "../modules/parent/parent.schema";
import { prisma } from "../config/database";
import * as authService from "../modules/auth/auth.service";
import * as videoService from "../modules/video/video.service";

async function runTests() {
  console.log("=== Testing Parent Auth, Child Defaults & Favorites ===");

  // 1. Zod schema tests for simplified 4-digit parent registration
  const validParent = registerParentSchema.safeParse({
    body: {
      fullName: "Abebe Bikila",
      phone: "0911223344",
      password: "4321",
      childNickname: "Liya",
      childAgeBand: "PRESCHOOL",
      childAvatarUrl: "https://example.com/hero.png",
    },
  });
  assert.equal(
    validParent.success,
    true,
    `Expected valid 4-digit parent payload to pass: ${JSON.stringify(validParent.error?.format())}`,
  );
  if (validParent.success) {
    assert.equal(validParent.data.body.dailyLimitMin, undefined);
  }

  const invalidNonDigitPass = registerParentSchema.safeParse({
    body: {
      fullName: "Abebe Bikila",
      phone: "0911223344",
      password: "abcd",
    },
  });
  assert.equal(invalidNonDigitPass.success, false, "Non-digit 4-char password must fail");

  const invalidShortPass = registerParentSchema.safeParse({
    body: {
      fullName: "Abebe Bikila",
      phone: "0911223344",
      password: "123",
    },
  });
  assert.equal(invalidShortPass.success, false, "3-digit password must fail");

  const missingPhone = registerParentSchema.safeParse({
    body: {
      fullName: "Abebe Bikila",
      password: "1234",
    },
  });
  assert.equal(missingPhone.success, false, "Missing phone must fail");

  // Child schemas allow null dailyLimitMin
  const childCreateNull = createChildProfileSchema.safeParse({
    body: {
      nickname: "Nahom",
      ageBand: "TODDLER",
      dailyLimitMin: null,
    },
  });
  assert.equal(childCreateNull.success, true, "Child create schema should allow null dailyLimitMin");

  const childUpdateNull = updateChildProfileSchema.safeParse({
    params: { id: "11111111-1111-4111-8111-111111111111" },
    body: { dailyLimitMin: null },
  });
  assert.equal(childUpdateNull.success, true, "Child update schema should allow null dailyLimitMin");

  // 2. Test authService.registerParent defaults (auto-PIN = 4-digit password, dailyLimitMin = null)
  let capturedParentData: any = null;
  let capturedChildData: any = null;

  const origFindUniqueUser = prisma.user.findUnique;
  const origTransaction = prisma.$transaction;
  const origVerificationCreate = prisma.verificationCode.create;
  const origRefreshCreate = prisma.refreshToken.create;

  try {
    (prisma.user as any).findUnique = async () => null;
    (prisma.verificationCode as any).create = async (args: any) => ({ id: "vc-1", ...args.data });
    (prisma.refreshToken as any).create = async (args: any) => ({ id: "rt-1", ...args.data });
    (prisma as any).$transaction = async (fn: any) => {
      const tx = {
        user: {
          create: async (args: any) => ({
            id: "user-1",
            ...args.data,
            createdAt: new Date(),
            updatedAt: new Date(),
          }),
        },
        parentProfile: {
          create: async (args: any) => {
            capturedParentData = args.data;
            return {
              id: "parent-1",
              ...args.data,
              createdAt: new Date(),
              updatedAt: new Date(),
            };
          },
        },
        childProfile: {
          create: async (args: any) => {
            capturedChildData = args.data;
            return {
              id: "child-1",
              ...args.data,
              createdAt: new Date(),
              updatedAt: new Date(),
            };
          },
        },
      };
      return fn(tx);
    };

    const regRes = await authService.registerParent({
      fullName: "Selamawit Tadesse",
      phone: "0911223344",
      password: "2580",
      childNickname: "Bini",
      childAgeBand: "PRESCHOOL",
      childAvatarUrl: "https://example.com/avatar.png",
    });

    assert.ok(capturedParentData.parentPinHash, "Parent PIN hash should be auto-created from 4-digit password");
    const pinMatches = await bcrypt.compare("2580", capturedParentData.parentPinHash);
    assert.equal(pinMatches, true, "Auto-created Parent PIN must match the 4-digit password");
    assert.equal(capturedChildData.dailyLimitMin, null, "Initial child dailyLimitMin must default to null (unlimited)");
    assert.equal(capturedChildData.avatarUrl, "https://example.com/avatar.png", "Initial child avatarUrl must be saved");
    assert.equal(regRes.parentProfile.hasParentPin, true);
  } finally {
    (prisma.user as any).findUnique = origFindUniqueUser;
    (prisma as any).$transaction = origTransaction;
    (prisma.verificationCode as any).create = origVerificationCreate;
    (prisma.refreshToken as any).create = origRefreshCreate;
  }

  // 3. Test child-scoped toggleFavorite (sibling A & B liking same video must NOT collide on userId)
  const fakeFavorites: any[] = [];
  const origVideoFind = prisma.video.findUnique;
  const origCreatorFind = prisma.creatorProfile.findUnique;
  const origFavFindFirst = prisma.favorite.findFirst;
  const origFavCreate = prisma.favorite.create;
  const origFavDelete = prisma.favorite.delete;
  const origFavCount = prisma.favorite.count;
  const origChildFindFirst = prisma.childProfile.findFirst;
  const origWatchFindFirst = prisma.watchHistory.findFirst;

  try {
    (prisma.video as any).findUnique = async () => ({
      id: "vid-1",
      title: "Sample Kid Video",
      status: "PUBLISHED",
      videoType: "LONG_FORM",
      ageBand: "PRESCHOOL",
      monetization: "FREE",
      originalStorageKey: "videos/sample.mp4",
      thumbnailUrl: "/thumb.jpg",
      creator: { userId: "creator-user-1" },
    });
    (prisma.childProfile as any).findFirst = async () => null;
    (prisma.watchHistory as any).findFirst = async () => null;
    (prisma.user as any).findUnique = async () => ({ role: "PARENT" });
    (prisma.creatorProfile as any).findUnique = async () => null;
    (prisma.favorite as any).findFirst = async (args: any) => {
      const w = args.where;
      return (
        fakeFavorites.find((f) => {
          if (f.videoId !== w.videoId) return false;
          if (w.childId) return f.childId === w.childId;
          if (w.userId) return f.userId === w.userId;
          if (w.OR) {
            return w.OR.some((cond: any) =>
              (cond.childId && f.childId === cond.childId) ||
              (cond.userId && f.userId === cond.userId),
            );
          }
          return false;
        }) || null
      );
    };
    (prisma.favorite as any).create = async (args: any) => {
      // Simulate DB unique constraint @@unique([videoId, userId])
      if (
        args.data.userId &&
        fakeFavorites.some((f) => f.videoId === args.data.videoId && f.userId === args.data.userId)
      ) {
        throw new Error("Unique constraint failed on the fields: (`video_id`,`user_id`)");
      }
      const row = { id: `fav-${fakeFavorites.length + 1}`, ...args.data };
      fakeFavorites.push(row);
      return row;
    };
    (prisma.favorite as any).delete = async (args: any) => {
      const idx = fakeFavorites.findIndex((f) => f.id === args.where.id);
      if (idx >= 0) fakeFavorites.splice(idx, 1);
    };
    (prisma.favorite as any).count = async (args: any) =>
      fakeFavorites.filter((f) => f.videoId === args.where.videoId).length;

    const childA = { id: "child-A", parentId: "parent-1", ageBand: "PRESCHOOL" } as any;
    const childB = { id: "child-B", parentId: "parent-1", ageBand: "SCHOOL_AGE" } as any;

    const resA = await videoService.toggleFavorite("vid-1", childA, "parent-user-1");
    assert.equal(resA.isFavorite, true);
    assert.equal(resA.totalLikes, 1);

    const resB = await videoService.toggleFavorite("vid-1", childB, "parent-user-1");
    assert.equal(resB.isFavorite, true, "Sibling B should independently favorite the same video");
    assert.equal(resB.totalLikes, 2, "Total likes should be 2 across two siblings");

    const origSubFindFirst = prisma.subscription.findFirst;
    try {
      // 4a. Unsubscribed parent must be denied playback with SUBSCRIPTION_REQUIRED
      (prisma.subscription as any).findFirst = async () => null;
      await assert.rejects(
        () =>
          videoService.getPlaybackAuthorization(
            "vid-1",
            { id: "parent-user-1", role: "PARENT" } as any,
          ),
        (err: any) =>
          err?.statusCode === 403 &&
          err?.details?.reason === "SUBSCRIPTION_REQUIRED",
      );

      // 4b. Active subscriber receives playback authorization
      (prisma.subscription as any).findFirst = async () => ({
        id: "sub-1",
        status: "ACTIVE",
        endDate: new Date(Date.now() + 86_400_000),
      });
      const playback = await videoService.getPlaybackAuthorization(
        "vid-1",
        { id: "parent-user-1", role: "PARENT" } as any,
      );
      assert.equal(playback.videoId, "vid-1");
      assert.ok(playback.playbackUrl.includes("videos/sample.mp4"));
    } finally {
      (prisma.subscription as any).findFirst = origSubFindFirst;
    }
  } finally {
    (prisma.video as any).findUnique = origVideoFind;
    (prisma.user as any).findUnique = origFindUniqueUser;
    (prisma.creatorProfile as any).findUnique = origCreatorFind;
    (prisma.favorite as any).findFirst = origFavFindFirst;
    (prisma.favorite as any).create = origFavCreate;
    (prisma.favorite as any).delete = origFavDelete;
    (prisma.favorite as any).count = origFavCount;
    (prisma.childProfile as any).findFirst = origChildFindFirst;
    (prisma.watchHistory as any).findFirst = origWatchFindFirst;
  }

  console.log("✅ All backend parent auth, child defaults, and favorites tests passed!");
}

runTests().catch((err) => {
  console.error("❌ Test failed:", err);
  process.exit(1);
});
