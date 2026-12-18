import { apiClient } from "@/lib/api-client";

export interface DashboardMetrics {
  totalUsers: number;
  totalParents: number;
  totalChildren: number;
  totalCreators: number;
  pendingCreators: number;
  totalVideos: number;
  pendingVideos: number;
  publishedVideos: number;
}

export interface DashboardActivityPoint {
  date: string;
  watchMinutes: number;
  newUsers: number;
}

export interface AdminUserListItem {
  id: string;
  email: string;
  phone: string;
  role: "PARENT" | "CREATOR" | "ADMIN" | "SUPER_ADMIN";
  status: "ACTIVE" | "PENDING_VERIFICATION" | "SUSPENDED" | "DELETED";
  createdAt: string;
  parentProfile?: {
    fullName: string;
    preferredLang?: string;
    childrenCount?: number;
    children?: Array<{
      id: string;
      nickname: string;
      avatarUrl?: string | null;
      ageBand: string;
      languagePref: string;
      dailyLimitMin?: number | null;
      bedtimeStart?: string | null;
      bedtimeEnd?: string | null;
      isActive: boolean;
      createdAt: string;
    }>;
  } | null;
  creatorProfile?: {
    id?: string;
    displayName: string;
    status: string;
    bio?: string;
    country?: string;
    paymentPref?: string;
    paymentAccount?: string;
    paymentPhone?: string;
    videosCount?: number;
  } | null;
  subscription?: {
    id: string;
    status: string;
    planName: string;
    interval: "MONTHLY" | "QUARTERLY" | "ANNUAL";
    priceEtb: number;
    priceUsd?: number | null;
    startDate: string;
    endDate: string;
    isActive: boolean;
    daysRemaining?: number;
  } | null;
}

export interface AdminVideoReportItem {
  id: string;
  videoId: string;
  userId?: string | null;
  childId?: string | null;
  reason: string;
  details?: string | null;
  status: "PENDING" | "REVIEWED" | "RESOLVED" | "DISMISSED";
  adminNotes?: string | null;
  resolvedAt?: string | null;
  createdAt: string;
  updatedAt: string;
  video: {
    id: string;
    title: string;
    thumbnailUrl?: string | null;
    status: string;
    creator?: {
      displayName: string;
    } | null;
  };
  user?: {
    id: string;
    email?: string | null;
    role: string;
  } | null;
  child?: {
    id: string;
    nickname: string;
    ageBand: string;
  } | null;
}

export interface AdminVideoListItem {
  id: string;
  creatorId: string;
  categoryId?: string | null;
  title: string;
  description?: string | null;
  videoType: "LONG_FORM" | "SHORT_FORM";
  ageBand: "PRESCHOOL" | "EARLY_ELEMENTARY" | "LATE_ELEMENTARY" | "ALL_AGES" | "TODDLER" | "EARLY_CHILDHOOD" | "PRE_TEEN";
  language: string;
  status: "UPLOADING" | "PROCESSING" | "PENDING_REVIEW" | "PUBLISHED" | "REJECTED";
  thumbnailUrl?: string | null;
  originalStorageKey?: string | null;
  hlsMasterKey?: string | null;
  playbackUrl?: string | null;
  tags: string[];
  rejectionReason?: string | null;
  durationSec?: number | null;
  durationSeconds?: number;
  viewsCount?: number;
  likesCount?: number;
  reportsCount?: number;
  totalWatchHours?: number;
  totalWatchMinutes?: number;
  totalWatchSeconds?: number;
  publishedAt?: string | null;
  createdAt: string;
  creator: {
    id: string;
    displayName: string;
    bio?: string | null;
    status?: string;
    user: {
      email: string;
      phone: string;
    };
  };
  category?: {
    id: string;
    name: string;
    slug: string;
  } | null;
}

export interface CreatorDocumentItem {
  id: string;
  documentType: string;
  fileUrl: string;
  status: "PENDING" | "VERIFIED" | "REJECTED";
  rejectionReason?: string | null;
  createdAt: string;
}

export interface AdminNotificationItem {
  id: string;
  title: string;
  message: string;
  type: string;
  entityType?: string | null;
  entityId?: string | null;
  isRead: boolean;
  createdAt: string;
}

export interface AdminCreatorListItem {
  id: string;
  userId: string;
  displayName: string;
  bio?: string | null;
  country: string;
  status: "PENDING_REVIEW" | "APPROVED" | "REJECTED" | "SUSPENDED";
  paymentPref: "TELEBIRR" | "CBE_BIRR" | "BANK_TRANSFER" | "STRIPE";
  paymentAccount?: string | null;
  paymentPhone?: string | null;
  paymentName?: string | null;
  createdAt: string;
  documents?: CreatorDocumentItem[];
  _count?: {
    videos?: number;
    documents?: number;
  };
  user: {
    email: string;
    phone: string;
    status: string;
  };
}

export interface AdminCategoryListItem {
  id: string;
  name: string;
  slug: string;
  description?: string | null;
  ageEligibility: "TODDLER" | "PRESCHOOL" | "SCHOOL_AGE" | "PRE_TEEN";
  iconUrl?: string | null;
  thumbnailUrl?: string | null;
  displayOrder: number;
  isActive: boolean;
  createdAt: string;
  _count?: {
    videos: number;
  };
}

export interface AdminAvatarItem {
  id: string;
  englishName: string;
  amharicName: string;
  englishTitle: string;
  amharicTitle: string;
  category: "HERO" | "CARTOON" | "ANIMAL" | "CULTURE";
  avatarUrl: string;
  badgeColor: string;
  displayOrder: number;
  isActive: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface AdminSubscriptionPlanItem {
  id: string;
  name: string;
  slug: string;
  description?: string | null;
  interval: "MONTHLY" | "QUARTERLY" | "ANNUAL";
  priceEtb: number;
  priceUsd?: number | null;
  trialDays: number;
  maxDevices: number;
  maxChildren: number;
  features: string[];
  isActive: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface AdminUserSubscription {
  id: string;
  parentId: string;
  planId: string;
  status: "ACTIVE" | "GRACE_PERIOD" | "EXPIRED" | "CANCELLED";
  startDate: string;
  endDate: string;
  autoRenew: boolean;
  cancelledAt?: string | null;
  createdAt: string;
  updatedAt: string;
  plan: {
    id: string;
    name: string;
    slug: string;
    interval: "MONTHLY" | "QUARTERLY" | "ANNUAL";
    priceEtb: number;
    priceUsd?: number | null;
  };
  isActive: boolean;
  daysRemaining: number;
}

export interface InternationalPaymentAccount {
  id: string;
  name: string;
  accountNumber: string;
  accountName: string;
  instructions?: string;
  logoUrl?: string;
}

export interface AdminPaymentSettings {
  telebirrAccount: string;
  telebirrAccountName: string;
  telebirrLogoUrl?: string;
  cbeAccount: string;
  cbeAccountName: string;
  cbeLogoUrl?: string;
  internationalAccounts?: InternationalPaymentAccount[];
  updatedAt?: string;
}

export interface AdminPaymentReceiptItem {
  id: string;
  reference: string;
  providerTxnId?: string | null;
  provider: "TELEBIRR" | "CBE_BIRR" | "INTERNATIONAL" | string;
  paymentRegion?: string;
  methodName?: string;
  amount: number;
  currency: string;
  status: "COMPLETED" | "FAILED" | "PENDING" | string;
  receiptImageUrl?: string | null;
  receiptSource?: string | null;
  paidAmount?: number | null;
  planName?: string | null;
  planInterval?: string | null;
  failureReason?: string | null;
  parentName: string;
  parentEmail?: string | null;
  parentPhone?: string | null;
  createdAt: string;
  completedAt?: string | null;
}

export interface MonetizationSettings {
  id: string;
  minWatchHours: number;
  ratePerWatchHourEtb: number;
  ratePer1kViewsEtb: number;
  ratePerLikeEtb: number;
  bonusPerCompletedViewEtb: number;
  updatedBy?: string | null;
  updatedAt: string;
}

export interface CreatorMonetizationSummary {
  creatorId: string;
  displayName: string;
  status: string;
  email?: string | null;
  phone?: string | null;
  paymentPref?: string | null;
  paymentAccount?: string | null;
  paymentPhone?: string | null;
  paymentName?: string | null;
  totalVideos: number;
  publishedVideos: number;
  totalViews: number;
  completedViews: number;
  totalLikes: number;
  totalWatchSec: number;
  totalWatchMinutes: number;
  totalWatchHours: number;
  watchHoursAboveThreshold: number;
  paidWatchSec: number;
  paidWatchHours: number;
  paidViews: number;
  paidLikes: number;
  paidCompletedViews: number;
  unpaidWatchHours: number;
  unpaidViews: number;
  unpaidLikes: number;
  unpaidCompletedViews: number;
  minWatchHoursRequired: number;
  isKycVerified: boolean;
  meetsWatchHours: boolean;
  isMonetized: boolean;
  watchHoursProgressPercent: number;
  currentBalance: number;
  totalEarnedEtb: number;
  totalPaidEtb: number;
  pendingPayoutsEtb: number;
  payoutsCount: number;
  lastPaidAt?: string | null;
  recommendedBreakdown: {
    watchHoursAmountEtb: number;
    viewsAmountEtb: number;
    likesAmountEtb: number;
    completedBonusEtb: number;
    totalRecommendedEtb: number;
  };
}

export interface AdminPayoutRecord {
  id: string;
  creatorId: string;
  creatorName: string;
  amount: number;
  currency: string;
  paymentMethod: string;
  paymentAccount: string;
  accountName?: string | null;
  status: "PENDING" | "APPROVED" | "DISBURSED" | "REJECTED";
  rejectionReason?: string | null;
  transactionRef?: string | null;
  notes?: string | null;
  metricsSnapshot?: Record<string, any> | null;
  disbursedAt?: string | null;
  createdAt: string;
}

export interface Pagination {
  page: number;
  limit: number;
  total: number;
  totalPages: number;
}

export const adminService = {
  // Dashboard Metrics
  getDashboard: async () => {
    const res = await apiClient.get<{
      metrics: DashboardMetrics;
      recentUsers: AdminUserListItem[];
      activitySeries?: DashboardActivityPoint[];
    }>("/admin/dashboard");
    return res.data;
  },

  // Video Moderation
  getVideos: async (params?: {
    status?: string;
    search?: string;
    page?: number;
    limit?: number;
  }) => {
    const query = new URLSearchParams();
    if (params?.status && params.status !== "ALL") query.append("status", params.status);
    if (params?.search) query.append("search", params.search);
    if (params?.page) query.append("page", params.page.toString());
    if (params?.limit) query.append("limit", params.limit.toString());

    const endpoint = `/admin/videos${query.toString() ? `?${query.toString()}` : ""}`;
    const res = await apiClient.get<AdminVideoListItem[]>(endpoint);
    return {
      videos: res.data || [],
      pagination: (res.meta as unknown as Pagination) || {
        page: 1,
        limit: 20,
        total: res.data?.length || 0,
        totalPages: 1,
      },
    };
  },

  getVideo: async (videoId: string) => {
    const res = await apiClient.get<AdminVideoListItem>(`/admin/videos/${videoId}`);
    return res.data;
  },

  approveVideo: async (videoId: string) => {
    const res = await apiClient.post<AdminVideoListItem>(
      `/admin/videos/${videoId}/approve`,
    );
    return res.data;
  },

  rejectVideo: async (videoId: string, reason?: string) => {
    const res = await apiClient.post<AdminVideoListItem>(
      `/admin/videos/${videoId}/reject`,
      { reason },
    );
    return res.data;
  },

  updateVideo: async (
    videoId: string,
    data: {
      title?: string;
      description?: string;
      ageBand?: string;
      categoryId?: string;
      status?: string;
    },
  ) => {
    const res = await apiClient.put<AdminVideoListItem>(
      `/admin/videos/${videoId}`,
      data,
    );
    return res.data;
  },

  // Creator Management
  getCreators: async (params?: {
    status?: string;
    page?: number;
    limit?: number;
  }) => {
    const query = new URLSearchParams();
    if (params?.status && params.status !== "ALL") query.append("status", params.status);
    if (params?.page) query.append("page", params.page.toString());
    if (params?.limit) query.append("limit", params.limit.toString());

    const endpoint = `/admin/creators${query.toString() ? `?${query.toString()}` : ""}`;
    const res = await apiClient.get<AdminCreatorListItem[]>(endpoint);
    return {
      creators: res.data || [],
      pagination: (res.meta as unknown as Pagination) || {
        page: 1,
        limit: 10,
        total: res.data?.length || 0,
        totalPages: 1,
      },
    };
  },

  approveCreator: async (creatorId: string) => {
    const res = await apiClient.post<AdminCreatorListItem>(
      `/admin/creators/${creatorId}/approve`,
    );
    return res.data;
  },

  rejectCreator: async (creatorId: string, reason?: string) => {
    const res = await apiClient.post<AdminCreatorListItem>(
      `/admin/creators/${creatorId}/reject`,
      { reason },
    );
    return res.data;
  },

  updateCreator: async (
    creatorId: string,
    data: Partial<AdminCreatorListItem>,
  ) => {
    const res = await apiClient.put<AdminCreatorListItem>(
      `/admin/creators/${creatorId}`,
      data,
    );
    return res.data;
  },

  // User Directory
  getUsers: async (params?: {
    role?: string;
    status?: string;
    search?: string;
    page?: number;
    limit?: number;
  }) => {
    const query = new URLSearchParams();
    if (params?.role) query.append("role", params.role);
    if (params?.status) query.append("status", params.status);
    if (params?.search) query.append("search", params.search);
    if (params?.page) query.append("page", params.page.toString());
    if (params?.limit) query.append("limit", params.limit.toString());

    const endpoint = `/admin/users${query.toString() ? `?${query.toString()}` : ""}`;
    const res = await apiClient.get<AdminUserListItem[]>(endpoint);
    return {
      users: res.data || [],
      pagination: (res.meta as unknown as Pagination) || {
        page: 1,
        limit: 10,
        total: res.data?.length || 0,
        totalPages: 1,
      },
    };
  },

  updateUserStatus: async (
    userId: string,
    status: "ACTIVE" | "PENDING_VERIFICATION" | "SUSPENDED" | "DELETED",
  ) => {
    const res = await apiClient.put<AdminUserListItem>(
      `/admin/users/${userId}/status`,
      { status },
    );
    return res.data;
  },

  updateUser: async (
    userId: string,
    data: {
      role?: string;
      status?: string;
      phone?: string;
      fullName?: string;
    },
  ) => {
    const res = await apiClient.put<AdminUserListItem>(
      `/admin/users/${userId}`,
      data,
    );
    return res.data;
  },

  grantUserSubscription: async (
    userId: string,
    data: {
      planId: string;
      durationDays?: number;
      extendExisting?: boolean;
      reason?: string;
      notify?: boolean;
    },
  ) => {
    const res = await apiClient.post<AdminUserSubscription>(
      `/admin/users/${userId}/subscription`,
      data,
    );
    return res.data;
  },

  revokeUserSubscription: async (
    userId: string,
    data?: {
      subscriptionId?: string;
      immediate?: boolean;
      reason?: string;
      notify?: boolean;
    },
  ) => {
    const res = await apiClient.post<AdminUserSubscription>(
      `/admin/users/${userId}/subscription/revoke`,
      data || {},
    );
    return res.data;
  },

  // Category Management
  getCategories: async () => {
    const res = await apiClient.get<AdminCategoryListItem[]>("/admin/categories");
    return res.data || [];
  },

  createCategory: async (data: {
    name: string;
    slug?: string;
    description?: string;
    ageEligibility?: "TODDLER" | "PRESCHOOL" | "SCHOOL_AGE" | "PRE_TEEN";
    iconUrl?: string;
    thumbnailUrl?: string;
    displayOrder?: number;
    isActive?: boolean;
  }) => {
    const res = await apiClient.post<AdminCategoryListItem>("/admin/categories", data);
    return res.data;
  },

  updateCategory: async (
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
  ) => {
    const res = await apiClient.put<AdminCategoryListItem>(`/admin/categories/${id}`, data);
    return res.data;
  },

  deleteCategory: async (id: string) => {
    const res = await apiClient.delete(`/admin/categories/${id}`);
    return res.data;
  },

  // Avatar Management
  getAvatars: async () => {
    const res = await apiClient.get<AdminAvatarItem[]>("/admin/avatars");
    return res.data || [];
  },

  createAvatar: async (data: {
    id?: string;
    englishName: string;
    amharicName: string;
    englishTitle?: string;
    amharicTitle?: string;
    category?: "HERO" | "CARTOON" | "ANIMAL" | "CULTURE";
    avatarUrl: string;
    badgeColor?: string;
    displayOrder?: number;
    isActive?: boolean;
  }) => {
    const res = await apiClient.post<AdminAvatarItem>("/admin/avatars", data);
    return res.data;
  },

  updateAvatar: async (
    id: string,
    data: Partial<Omit<AdminAvatarItem, "id" | "createdAt" | "updatedAt">>,
  ) => {
    const res = await apiClient.put<AdminAvatarItem>(`/admin/avatars/${id}`, data);
    return res.data;
  },

  deleteAvatar: async (id: string) => {
    const res = await apiClient.delete(`/admin/avatars/${id}`);
    return res.data;
  },

  // User & Creator Details
  getUser: async (userId: string) => {
    const res = await apiClient.get<any>(`/admin/users/${userId}`);
    return res.data;
  },

  getCreator: async (creatorId: string) => {
    const res = await apiClient.get<any>(`/admin/creators/${creatorId}`);
    return res.data;
  },

  // Dispute & Video Reports Management
  getVideoReports: async (params?: {
    status?: string;
    page?: number;
    limit?: number;
  }) => {
    const query = new URLSearchParams();
    if (params?.status && params.status !== "ALL") query.append("status", params.status);
    if (params?.page) query.append("page", params.page.toString());
    if (params?.limit) query.append("limit", params.limit.toString());

    const endpoint = `/admin/reports${query.toString() ? `?${query.toString()}` : ""}`;
    const res = await apiClient.get<AdminVideoReportItem[]>(endpoint);
    return {
      reports: res.data || [],
      pagination: (res.meta as unknown as Pagination) || {
        page: 1,
        limit: 20,
        total: res.data?.length || 0,
        totalPages: 1,
      },
    };
  },

  resolveVideoReport: async (
    reportId: string,
    data: {
      status: "RESOLVED" | "DISMISSED" | "REVIEWED";
      adminNotes?: string;
    },
  ) => {
    const res = await apiClient.patch<AdminVideoReportItem>(
      `/admin/reports/${reportId}`,
      data,
    );
    return res.data;
  },

  // Subscription Plan Pricing Management (ETB Birr & USD Dollar via Backend API)
  getSubscriptionPlans: async () => {
    try {
      const res = await apiClient.get<AdminSubscriptionPlanItem[]>("/admin/plans");
      if (res.data && Array.isArray(res.data) && res.data.length > 0) {
        return res.data.filter(
          (p) =>
            p.slug !== "free" &&
            !p.name.toLowerCase().includes("free") &&
            (Number(p.priceEtb) > 0 || Number(p.priceUsd) > 0),
        );
      }
    } catch (_) {}

    try {
      const res = await apiClient.get<AdminSubscriptionPlanItem[]>("/subscriptions/plans");
      if (res.data && Array.isArray(res.data)) {
        return res.data.filter(
          (p) =>
            p.slug !== "free" &&
            !p.name.toLowerCase().includes("free") &&
            (Number(p.priceEtb) > 0 || Number(p.priceUsd) > 0),
        );
      }
    } catch (_) {}

    return [];
  },

  updateSubscriptionPlan: async (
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
    },
  ) => {
    try {
      const res = await apiClient.put<AdminSubscriptionPlanItem>(`/admin/plans/${id}`, data);
      return res.data;
    } catch (_) {
      const res = await apiClient.put<AdminSubscriptionPlanItem>(`/subscriptions/plans/${id}`, data);
      return res.data;
    }
  },

  getPaymentSettings: async () => {
    const res = await apiClient.get<AdminPaymentSettings>("/admin/payment-settings");
    return res.data;
  },

  updatePaymentSettings: async (data: {
    telebirrAccount?: string;
    telebirrAccountName?: string;
    telebirrLogoUrl?: string;
    cbeAccount?: string;
    cbeAccountName?: string;
    cbeLogoUrl?: string;
    internationalAccounts?: InternationalPaymentAccount[];
  }) => {
    const res = await apiClient.put<AdminPaymentSettings>("/admin/payment-settings", data);
    return res.data;
  },

  approvePaymentReceipt: async (transactionId: string) => {
    const res = await apiClient.post(`/admin/payment-receipts/${transactionId}/approve`, {});
    return res.data;
  },

  rejectPaymentReceipt: async (transactionId: string, reason?: string) => {
    const res = await apiClient.post(`/admin/payment-receipts/${transactionId}/reject`, { reason });
    return res.data;
  },

  getPaymentReceipts: async (params?: {
    status?: string;
    provider?: string;
    page?: number;
    limit?: number;
  }) => {
    const searchParams = new URLSearchParams();
    if (params?.status && params.status !== "ALL") searchParams.set("status", params.status);
    if (params?.provider && params.provider !== "ALL") searchParams.set("provider", params.provider);
    if (params?.page) searchParams.set("page", String(params.page));
    if (params?.limit) searchParams.set("limit", String(params.limit));
    const qs = searchParams.toString();
    const res = await apiClient.get<AdminPaymentReceiptItem[]>(
      `/admin/payment-receipts${qs ? `?${qs}` : ""}`,
    );
    return {
      items: res.data || [],
      meta: res.meta,
    };
  },

  // Creator Monetization & Admin Payout Console
  getMonetizationSettings: async () => {
    const res = await apiClient.get<MonetizationSettings>("/admin/payouts/settings");
    return res.data;
  },

  updateMonetizationSettings: async (data: {
    minWatchHours?: number;
    ratePerWatchHourEtb?: number;
    ratePer1kViewsEtb?: number;
    ratePerLikeEtb?: number;
    bonusPerCompletedViewEtb?: number;
  }) => {
    const res = await apiClient.put<MonetizationSettings>("/admin/payouts/settings", data);
    return res.data;
  },

  getCreatorMonetizationReport: async () => {
    const res = await apiClient.get<{
      settings: MonetizationSettings;
      creators: CreatorMonetizationSummary[];
    }>("/admin/payouts/creators");
    return res.data;
  },

  creditCreatorEarnings: async (data: {
    creatorId: string;
    notes?: string;
  }) => {
    const res = await apiClient.post("/admin/payouts/credit-earnings", data);
    return res.data;
  },

  payCreator: async (data: {
    creatorId: string;
    amount: number;
    paymentMethod?: "TELEBIRR" | "CBE_BIRR" | "BANK_TRANSFER";
    paymentAccount?: string;
    accountName?: string;
    transactionRef?: string;
    notes?: string;
  }) => {
    const res = await apiClient.post<AdminPayoutRecord>("/admin/payouts/pay-creator", data);
    return res.data;
  },

  getAllPayouts: async (params?: { status?: string; page?: number; limit?: number }) => {
    const query = new URLSearchParams();
    if (params?.status && params.status !== "ALL") query.append("status", params.status);
    if (params?.page) query.append("page", params.page.toString());
    if (params?.limit) query.append("limit", params.limit.toString());
    const res = await apiClient.get<{
      withdrawals: AdminPayoutRecord[];
      pagination: Pagination;
    }>(`/admin/payouts${query.toString() ? `?${query.toString()}` : ""}`);
    return res.data;
  },

  approvePayout: async (withdrawalId: string, data?: { amount?: number; notes?: string }) => {
    const res = await apiClient.post<AdminPayoutRecord>(
      `/admin/payouts/${withdrawalId}/approve`,
      data || {},
    );
    return res.data;
  },

  disbursePayout: async (
    withdrawalId: string,
    data?: { amount?: number; transactionRef?: string; notes?: string },
  ) => {
    const res = await apiClient.post<AdminPayoutRecord>(
      `/admin/payouts/${withdrawalId}/disburse`,
      data || {},
    );
    return res.data;
  },

  rejectPayout: async (withdrawalId: string, reason: string) => {
    const res = await apiClient.post<AdminPayoutRecord>(
      `/admin/payouts/${withdrawalId}/reject`,
      { reason },
    );
    return res.data;
  },

  getNotifications: async (limit = 30) => {
    const res = await apiClient.get<{
      items: AdminNotificationItem[];
      unreadCount: number;
    }>(`/notifications?limit=${limit}`);
    return res.data;
  },

  markNotificationRead: async (id: string) => {
    await apiClient.post(`/notifications/${id}/read`);
  },

  markAllNotificationsRead: async () => {
    await apiClient.post("/notifications/read-all");
  },
};
