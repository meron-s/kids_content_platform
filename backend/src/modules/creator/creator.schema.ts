import { z } from "zod";

export const initiateUploadSchema = z.object({
  body: z.object({
    videoId: z.string().uuid().optional(),
    contentType: z
      .string()
      .regex(/^video\/(mp4|webm|quicktime|x-matroska)$/, {
        message: "Only mp4, webm, or mov video formats are supported",
      })
      .default("video/mp4"),
    title: z.string().min(2).optional(),
    description: z.string().max(2000).optional(),
    videoType: z.enum(["SHORT_FORM", "LONG_FORM"]).default("LONG_FORM"),
    ageBand: z
      .enum(["TODDLER", "PRESCHOOL", "SCHOOL_AGE", "PRE_TEEN"])
      .optional(),
    language: z.enum(["am", "en", "om", "ti"]).optional(),
    tags: z.array(z.string()).max(20).optional(),
    thumbnailUrl: z.string().url().or(z.literal("")).nullable().optional(),
    durationSec: z.number().int().positive().optional(),
    categoryId: z.string().uuid().nullable().optional(),
  }),
});

export const completeUploadSchema = z.object({
  body: z.object({
    videoId: z.string().uuid("Valid video ID is required"),
  }),
});

export const createVideoSchema = z.object({
  body: z.object({
    title: z.string().min(2, "Title must be at least 2 characters"),
    description: z.string().max(2000).optional(),
    categoryId: z.string().uuid().optional(),
    videoType: z.enum(["SHORT_FORM", "LONG_FORM"]).default("LONG_FORM"),
    ageBand: z
      .enum(["TODDLER", "PRESCHOOL", "SCHOOL_AGE", "PRE_TEEN"])
      .default("PRESCHOOL"),
    language: z.enum(["am", "en", "om", "ti"]).default("am"),
    tags: z.array(z.string()).max(20).optional(),
    monetization: z.enum(["FREE", "PREMIUM", "AD_SUPPORTED"]).default("FREE"),
    thumbnailUrl: z.string().url().or(z.literal("")).nullable().optional(),
    durationSec: z.number().int().positive().optional(),
  }),
});

export const updateVideoSchema = z.object({
  params: z.object({
    id: z.string().uuid("Valid video UUID is required"),
  }),
  body: z.object({
    title: z.string().min(2).optional(),
    description: z.string().max(2000).optional(),
    categoryId: z.string().uuid().nullable().optional(),
    videoType: z.enum(["SHORT_FORM", "LONG_FORM"]).optional(),
    ageBand: z
      .enum(["TODDLER", "PRESCHOOL", "SCHOOL_AGE", "PRE_TEEN"])
      .optional(),
    language: z.enum(["am", "en", "om", "ti"]).optional(),
    tags: z.array(z.string()).max(20).optional(),
    monetization: z.enum(["FREE", "PREMIUM", "AD_SUPPORTED"]).optional(),
    thumbnailUrl: z.string().url().or(z.literal("")).nullable().optional(),
    durationSec: z.number().int().positive().optional(),
  }),
});

export const videoIdParamSchema = z.object({
  params: z.object({
    id: z.string().uuid("Valid video UUID is required"),
  }),
});

export const listCreatorVideosQuerySchema = z.object({
  query: z.object({
    status: z
      .enum([
        "DRAFT",
        "UPLOADING",
        "UPLOADED",
        "PROCESSING",
        "PROCESSING_FAILED",
        "PENDING_REVIEW",
        "UNDER_REVIEW",
        "APPROVED",
        "SCHEDULED",
        "PUBLISHED",
        "REJECTED",
        "SUSPENDED",
      ])
      .optional(),
    page: z
      .string()
      .optional()
      .transform((val) => (val ? parseInt(val, 10) : 1)),
    limit: z
      .string()
      .optional()
      .transform((val) => (val ? parseInt(val, 10) : 20)),
  }),
});

export const updateCreatorProfileSchema = z.object({
  body: z.object({
    displayName: z.string().min(2).optional(),
    bio: z.string().max(1000).optional(),
    country: z.string().length(2).optional(),
    paymentPref: z.enum(["TELEBIRR", "CBE", "CBE_BIRR"]).optional(),
    paymentAccount: z.string().max(100).optional(),
    paymentPhone: z.string().max(30).optional(),
    paymentName: z.string().max(100).optional(),
    telebirrAccountName: z.string().max(100).optional(),
    cbeAccountName: z.string().max(100).optional(),
  }),
});
