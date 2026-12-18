import { prisma } from "../../config/database";
import { NotFoundError } from "../../errors/app-error";

export interface LogAdminActionInput {
  adminId: string;
  action: string;
  targetType: string;
  targetId?: string | null;
  details?: Record<string, any> | null;
  ipAddress?: string | null;
}

export interface AuditLogFilter {
  page?: number;
  limit?: number;
  adminId?: string;
  action?: string;
  targetType?: string;
  targetId?: string;
  search?: string;
  startDate?: string;
  endDate?: string;
}

export async function logAdminAction(input: LogAdminActionInput) {
  try {
    return await prisma.auditLog.create({
      data: {
        adminId: input.adminId,
        action: input.action,
        targetType: input.targetType,
        targetId: input.targetId || null,
        details: input.details ? (input.details as any) : undefined,
        ipAddress: input.ipAddress || null,
      },
    });
  } catch (error) {
    console.error("[AuditService] Failed to write audit log:", error);
    return null;
  }
}

export async function listAuditLogs(filter: AuditLogFilter) {
  const page = filter.page && filter.page > 0 ? Number(filter.page) : 1;
  const limit = filter.limit && filter.limit > 0 ? Number(filter.limit) : 20;
  const skip = (page - 1) * limit;

  const where: any = {};

  if (filter.adminId) {
    where.adminId = filter.adminId;
  }
  if (filter.action) {
    where.action = filter.action;
  }
  if (filter.targetType) {
    where.targetType = filter.targetType;
  }
  if (filter.targetId) {
    where.targetId = filter.targetId;
  }
  if (filter.startDate || filter.endDate) {
    where.createdAt = {};
    if (filter.startDate) {
      where.createdAt.gte = new Date(filter.startDate);
    }
    if (filter.endDate) {
      where.createdAt.lte = new Date(filter.endDate);
    }
  }
  if (filter.search) {
    where.OR = [
      { action: { contains: filter.search, mode: "insensitive" } },
      { targetType: { contains: filter.search, mode: "insensitive" } },
      { targetId: { contains: filter.search, mode: "insensitive" } },
    ];
  }

  const [total, auditLogs] = await Promise.all([
    prisma.auditLog.count({ where }),
    prisma.auditLog.findMany({
      where,
      skip,
      take: limit,
      orderBy: { createdAt: "desc" },
      include: {
        admin: {
          select: {
            id: true,
            email: true,
            phone: true,
            role: true,
          },
        },
      },
    }),
  ]);

  return {
    auditLogs,
    pagination: {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
    },
  };
}

export async function getAuditLogById(id: string) {
  const log = await prisma.auditLog.findUnique({
    where: { id },
    include: {
      admin: {
        select: {
          id: true,
          email: true,
          phone: true,
          role: true,
        },
      },
    },
  });

  if (!log) {
    throw new NotFoundError("Audit log not found");
  }

  return log;
}
