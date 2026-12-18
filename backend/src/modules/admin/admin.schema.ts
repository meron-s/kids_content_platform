import { z } from "zod";

export const listUsersQuerySchema = z.object({
  query: z.object({
    page: z
      .string()
      .optional()
      .transform((val) => (val ? parseInt(val, 10) : 1)),
    limit: z
      .string()
      .optional()
      .transform((val) => (val ? parseInt(val, 10) : 10)),
    role: z
      .enum(["PARENT", "CREATOR", "ADMIN", "SUPER_ADMIN", "MODERATOR"])
      .optional(),
    status: z
      .enum(["ACTIVE", "PENDING_VERIFICATION", "SUSPENDED", "DEACTIVATED"])
      .optional(),
    search: z.string().optional(),
  }),
});

export const userIdParamSchema = z.object({
  params: z.object({
    id: z.string().uuid("Invalid user UUID"),
  }),
});

export const updateUserStatusSchema = z.object({
  params: z.object({
    id: z.string().uuid("Invalid user UUID"),
  }),
  body: z.object({
    status: z.enum([
      "ACTIVE",
      "PENDING_VERIFICATION",
      "SUSPENDED",
      "DEACTIVATED",
    ]),
    reason: z.string().max(250).optional(),
  }),
});

export const grantUserSubscriptionSchema = z.object({
  params: z.object({
    id: z.string().uuid("Invalid user UUID"),
  }),
  body: z.object({
    planId: z.string().uuid("Invalid subscription plan UUID"),
    durationDays: z.number().int().min(1).max(3650).optional(),
    extendExisting: z.boolean().optional(),
    reason: z.string().max(500).optional(),
    notify: z.boolean().optional(),
  }),
});

export const revokeUserSubscriptionSchema = z.object({
  params: z.object({
    id: z.string().uuid("Invalid user UUID"),
  }),
  body: z
    .object({
      subscriptionId: z.string().uuid("Invalid subscription UUID").optional(),
      immediate: z.boolean().optional(),
      reason: z.string().max(500).optional(),
      notify: z.boolean().optional(),
    })
    .optional(),
});

export const listCreatorsQuerySchema = z.object({
  query: z.object({
    page: z
      .string()
      .optional()
      .transform((val) => (val ? parseInt(val, 10) : 1)),
    limit: z
      .string()
      .optional()
      .transform((val) => (val ? parseInt(val, 10) : 10)),
    status: z
      .enum(["PENDING_REVIEW", "APPROVED", "REJECTED", "SUSPENDED"])
      .optional(),
    search: z.string().optional(),
  }),
});

export const creatorIdParamSchema = z.object({
  params: z.object({
    id: z.string().uuid("Invalid creator profile UUID"),
  }),
});

export const rejectCreatorSchema = z.object({
  params: z.object({
    id: z.string().uuid("Invalid creator profile UUID"),
  }),
  body: z.object({
    reason: z.string().min(3, "Rejection reason must be provided").max(500),
  }),
});

export const createCategorySchema = z.object({
  body: z.object({
    name: z.string().min(2, "Category name must be at least 2 characters"),
    slug: z.string().optional(),
    description: z.string().optional(),
    ageEligibility: z
      .enum(["TODDLER", "PRESCHOOL", "SCHOOL_AGE", "PRE_TEEN"])
      .optional(),
    iconUrl: z.string().optional(),
    thumbnailUrl: z.string().optional(),
    displayOrder: z.number().int().optional(),
    isActive: z.boolean().optional(),
  }),
});

export const updateCategorySchema = z.object({
  params: z.object({
    id: z.string().uuid("Invalid category UUID"),
  }),
  body: z.object({
    name: z.string().min(2).optional(),
    slug: z.string().optional(),
    description: z.string().optional(),
    ageEligibility: z
      .enum(["TODDLER", "PRESCHOOL", "SCHOOL_AGE", "PRE_TEEN"])
      .optional(),
    iconUrl: z.string().optional(),
    thumbnailUrl: z.string().optional(),
    displayOrder: z.number().int().optional(),
    isActive: z.boolean().optional(),
  }),
});

export const categoryIdParamSchema = z.object({
  params: z.object({
    id: z.string().uuid("Invalid category UUID"),
  }),
});
