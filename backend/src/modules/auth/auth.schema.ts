import { z } from "zod";

export const registerParentSchema = z.object({
  body: z.object({
    fullName: z.string().min(2, "Full name must be at least 2 characters"),
    phone: z
      .string()
      .transform((v) => v.trim())
      .refine(
        (val) => {
          const digits = val.replace(/\D/g, "");
          return digits.length >= 9 && digits.length <= 15;
        },
        "Must be a valid mobile phone number",
      ),
    email: z
      .string()
      .optional()
      .nullable()
      .transform((v) => (v && v.trim().length > 0 ? v.trim() : undefined))
      .refine(
        (val) => !val || /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(val),
        "Invalid email address format",
      ),
    password: z
      .string()
      .length(4, "Password must be exactly 4 digits")
      .regex(/^\d{4}$/, "Password must be 4 digits only"),
    parentPin: z
      .string()
      .length(4, "Parent PIN must be exactly 4 digits")
      .regex(/^\d{4}$/, "Parent PIN must be digits only")
      .optional()
      .nullable()
      .transform((v) => (v && v.trim().length > 0 ? v.trim() : undefined)),
    preferredLang: z.enum(["am", "en", "om", "ti"]).default("am"),
    childNickname: z.string().optional().nullable(),
    childAvatarUrl: z.string().optional().nullable(),
    childAgeBand: z
      .enum(["TODDLER", "PRESCHOOL", "SCHOOL_AGE", "PRE_TEEN"])
      .optional()
      .nullable(),
    dailyLimitMin: z.number().int().min(0).max(480).optional().nullable(),
  }),
});

export const registerCreatorSchema = z.object({
  body: z.object({
    displayName: z
      .string()
      .min(2, "Display name must be at least 2 characters"),
    email: z
      .string()
      .trim()
      .refine(
        (val) => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(val),
        "Valid business or personal email is required",
      ),
    phone: z
      .string()
      .optional()
      .nullable()
      .transform((v) => (v && v.trim().length > 0 ? v.trim() : undefined)),
    password: z
      .string()
      .length(4, "Password must be exactly 4 digits")
      .regex(/^\d{4}$/, "Password must be 4 digits only"),
    country: z.string().default("ET"),
    bio: z
      .string()
      .max(500)
      .optional()
      .nullable()
      .transform((v) => (v && v.trim().length > 0 ? v.trim() : undefined)),
    paymentPref: z
      .enum(["TELEBIRR", "CBE", "CBE_BIRR"])
      .optional()
      .nullable(),
    paymentAccount: z.string().optional().nullable(),
    paymentPhone: z.string().optional().nullable(),
    paymentName: z.string().optional().nullable(),
    telebirrAccountName: z.string().optional().nullable(),
    cbeAccountName: z.string().optional().nullable(),
    kycDocumentType: z
      .enum(["NATIONAL_ID", "PASSPORT", "TIN_CERTIFICATE", "BUSINESS_LICENSE"])
      .optional()
      .nullable(),
    kycMediaData: z.string().optional().nullable(),
    kycContentType: z.string().optional().nullable(),
  }),
});

export const loginSchema = z.object({
  body: z.object({
    identifier: z.string().min(3, "Phone or email identifier is required"),
    password: z.string().min(1, "Password is required"),
    deviceInfo: z.string().optional(),
  }),
});

export const verifyPhoneSchema = z.object({
  body: z.object({
    phone: z.string().min(9, "Phone number is required"),
    code: z.string().length(6, "Verification OTP code must be 6 digits"),
  }),
});

export const verifyEmailSchema = z.object({
  body: z.object({
    email: z.string().email("Valid email is required"),
    code: z.string().min(6, "Verification code is required"),
  }),
});

export const forgotPasswordSchema = z.object({
  body: z.object({
    identifier: z.string().min(3, "Phone or email identifier is required"),
  }),
});

export const resetPasswordSchema = z.object({
  body: z.object({
    identifier: z.string().min(3, "Phone or email is required"),
    code: z.string().min(6, "Reset code is required"),
    newPassword: z
      .string()
      .min(8, "New password must be at least 8 characters"),
  }),
});

export const refreshTokenSchema = z.object({
  body: z.object({
    refreshToken: z.string().min(1, "Refresh token is required"),
    deviceInfo: z.string().optional(),
  }),
});

export const verifyParentPinSchema = z.object({
  body: z.object({
    pin: z.string().length(4, "Parent PIN must be exactly 4 digits"),
  }),
});
