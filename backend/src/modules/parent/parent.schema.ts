import { z } from "zod";

export const updateParentProfileSchema = z.object({
  body: z.object({
    fullName: z.string().min(2).optional(),
    avatarUrl: z.string().optional(),
    preferredLang: z.enum(["am", "en", "om", "ti"]).optional(),
    parentPin: z
      .string()
      .length(4)
      .regex(/^\d{4}$/)
      .optional(),
  }),
});

export const createChildProfileSchema = z.object({
  body: z.object({
    nickname: z.string().min(1, "Child nickname is required"),
    avatarUrl: z.string().optional(),
    ageBand: z.enum(["TODDLER", "PRESCHOOL", "SCHOOL_AGE", "PRE_TEEN"]),
    birthDate: z.string().datetime().optional(),
    languagePref: z.enum(["am", "en", "om", "ti"]).default("am"),
    dailyLimitMin: z.number().int().min(0).max(480).nullable().optional(),
    bedtimeStart: z
      .string()
      .regex(/^([01]\d|2[0-3]):([0-5]\d)$/)
      .optional(),
    bedtimeEnd: z
      .string()
      .regex(/^([01]\d|2[0-3]):([0-5]\d)$/)
      .optional(),
  }),
});

export const updateChildProfileSchema = z.object({
  params: z.object({
    id: z.string().uuid(),
  }),
  body: z.object({
    nickname: z.string().min(1).optional(),
    avatarUrl: z.string().optional(),
    ageBand: z
      .enum(["TODDLER", "PRESCHOOL", "SCHOOL_AGE", "PRE_TEEN"])
      .optional(),
    languagePref: z.enum(["am", "en", "om", "ti"]).optional(),
    dailyLimitMin: z.number().int().min(0).max(480).nullable().optional(),
    bedtimeStart: z
      .string()
      .regex(/^([01]\d|2[0-3]):([0-5]\d)$/)
      .optional(),
    bedtimeEnd: z
      .string()
      .regex(/^([01]\d|2[0-3]):([0-5]\d)$/)
      .optional(),
  }),
});

export const uploadAvatarSchema = z.object({
  body: z.object({
    avatarData: z.string().min(1, "Avatar image data or URL is required"),
    contentType: z.string().optional(),
    childId: z.string().uuid().optional(),
  }),
});

export const childIdParamSchema = z.object({
  params: z.object({
    id: z.string().uuid(),
  }),
});

export const deleteChildProfileSchema = z.object({
  params: z.object({
    id: z.string().uuid(),
  }),
  body: z.object({
    parentPin: z
      .string()
      .length(4, "Parent PIN must be 4 digits")
      .regex(/^\d{4}$/, "Parent PIN must be digits only"),
  }),
});

export const setParentPinSchema = z.object({
  body: z.object({
    pin: z
      .string()
      .length(4, "Parent PIN must be exactly 4 digits")
      .regex(/^\d{4}$/, "Parent PIN must be digits only"),
  }),
});

export const changeParentPinSchema = z.object({
  body: z.object({
    currentPin: z
      .string()
      .length(4, "Current PIN must be 4 digits")
      .regex(/^\d{4}$/, "Current PIN must be digits only"),
    newPin: z
      .string()
      .length(4, "New PIN must be 4 digits")
      .regex(/^\d{4}$/, "New PIN must be digits only"),
  }),
});

export const resetParentPinSchema = z.object({
  body: z.object({
    password: z.string().min(1, "Account password is required to reset PIN"),
    newPin: z
      .string()
      .length(4, "New PIN must be 4 digits")
      .regex(/^\d{4}$/, "New PIN must be digits only"),
  }),
});
