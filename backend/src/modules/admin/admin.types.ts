import { UserRole, UserStatus, CreatorStatus } from "@prisma/client";

export interface UserListFilter {
  page?: number;
  limit?: number;
  role?: UserRole;
  status?: UserStatus;
  search?: string;
}

export interface CreatorListFilter {
  page?: number;
  limit?: number;
  status?: CreatorStatus;
  search?: string;
}

export interface UpdateUserStatusInput {
  status: UserStatus;
  reason?: string;
}

export interface RejectCreatorInput {
  reason?: string;
}

export interface GrantSubscriptionInput {
  planId: string;
  durationDays?: number;
  extendExisting?: boolean;
  reason?: string;
  notify?: boolean;
}

export interface RevokeSubscriptionInput {
  subscriptionId?: string;
  immediate?: boolean;
  reason?: string;
  notify?: boolean;
}
