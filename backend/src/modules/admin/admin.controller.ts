import { Request, Response, NextFunction } from "express";
import * as adminService from "./admin.service";
import * as avatarService from "./avatar.service";
import * as auditService from "./audit.service";
import * as paymentAccountsService from "../payment/payment-accounts.service";
import { formatSuccessResponse } from "../../utils/response";

export async function getDashboard(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const stats = await adminService.getDashboardStats();
    res
      .status(200)
      .json(formatSuccessResponse(stats, "Admin dashboard statistics"));
  } catch (error) {
    next(error);
  }
}

export async function getUsers(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await adminService.listUsers({
      page: req.query.page ? parseInt(req.query.page as string, 10) : 1,
      limit: req.query.limit ? parseInt(req.query.limit as string, 10) : 10,
      role: req.query.role as any,
      status: req.query.status as any,
      search: req.query.search as string,
    });
    res
      .status(200)
      .json(
        formatSuccessResponse(
          result.users,
          "Users retrieved",
          result.pagination,
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function getUser(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const user = await adminService.getUserById(req.params.id);
    res.status(200).json(formatSuccessResponse(user, "User details retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function changeUserStatus(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const updated = await adminService.updateUserStatus(
      req.params.id,
      req.body,
      req.user?.id,
      req.ip,
    );
    res
      .status(200)
      .json(formatSuccessResponse(updated, "User status updated successfully"));
  } catch (error) {
    next(error);
  }
}

export async function grantUserSubscription(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const subscription = await adminService.grantUserSubscription(
      req.params.id,
      req.body,
      req.user?.id,
      req.ip,
    );
    res
      .status(201)
      .json(
        formatSuccessResponse(subscription, "Subscription granted successfully"),
      );
  } catch (error) {
    next(error);
  }
}

export async function revokeUserSubscription(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const subscription = await adminService.revokeUserSubscription(
      req.params.id,
      req.body || {},
      req.user?.id,
      req.ip,
    );
    res
      .status(200)
      .json(
        formatSuccessResponse(subscription, "Subscription revoked successfully"),
      );
  } catch (error) {
    next(error);
  }
}

export async function getCreators(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await adminService.listCreators({
      page: req.query.page ? parseInt(req.query.page as string, 10) : 1,
      limit: req.query.limit ? parseInt(req.query.limit as string, 10) : 10,
      status: req.query.status as any,
      search: req.query.search as string,
    });
    res
      .status(200)
      .json(
        formatSuccessResponse(
          result.creators,
          "Creators retrieved",
          result.pagination,
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function getCreatorByIdHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const creator = await adminService.getCreatorById(req.params.id);
    res.status(200).json(formatSuccessResponse(creator, "Creator details retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function approveCreatorHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const approved = await adminService.approveCreator(
      req.params.id,
      req.user?.id,
      req.ip,
    );
    res
      .status(200)
      .json(formatSuccessResponse(approved, "Creator approved successfully"));
  } catch (error) {
    next(error);
  }
}

export async function rejectCreatorHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const rejected = await adminService.rejectCreator(
      req.params.id,
      req.body,
      req.user?.id,
      req.ip,
    );
    res.status(200).json(formatSuccessResponse(rejected, "Creator rejected"));
  } catch (error) {
    next(error);
  }
}

export async function getCreatorVerificationsHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const status = req.query.status as string | undefined;
    const list = await adminService.listCreatorVerifications({ status });
    res.status(200).json(formatSuccessResponse(list));
  } catch (error) {
    next(error);
  }
}

export async function getVideosHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await adminService.listVideos({
      status: req.query.status as string,
      search: req.query.search as string,
      page: req.query.page ? Number(req.query.page) : undefined,
      limit: req.query.limit ? Number(req.query.limit) : undefined,
    });
    res
      .status(200)
      .json(
        formatSuccessResponse(
          result.videos,
          "Videos retrieved successfully",
          result.pagination,
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function getVideoHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const video = await adminService.getVideoById(req.params.id);
    res
      .status(200)
      .json(formatSuccessResponse(video, "Video details retrieved successfully"));
  } catch (error) {
    next(error);
  }
}

export async function approveVideoHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const approved = await adminService.approveVideo(
      req.params.id,
      req.user?.id,
      req.ip,
    );
    res
      .status(200)
      .json(formatSuccessResponse(approved, "Video approved and published"));
  } catch (error) {
    next(error);
  }
}

export async function rejectVideoHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const rejected = await adminService.rejectVideo(
      req.params.id,
      req.body && req.body.reason,
      req.user?.id,
      req.ip,
    );
    res
      .status(200)
      .json(formatSuccessResponse(rejected, "Video rejected"));
  } catch (error) {
    next(error);
  }
}

export async function getCategoriesHandler(
  _req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const categories = await adminService.listCategories();
    res
      .status(200)
      .json(formatSuccessResponse(categories, "Categories retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function createCategoryHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const created = await adminService.createCategory(
      req.body,
      req.user?.id,
      req.ip,
    );
    res
      .status(201)
      .json(formatSuccessResponse(created, "Category created successfully"));
  } catch (error) {
    next(error);
  }
}

export async function updateCategoryHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const updated = await adminService.updateCategory(
      req.params.id,
      req.body,
      req.user?.id,
      req.ip,
    );
    res
      .status(200)
      .json(formatSuccessResponse(updated, "Category updated successfully"));
  } catch (error) {
    next(error);
  }
}

export async function deleteCategoryHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    await adminService.deleteCategory(
      req.params.id,
      req.user?.id,
      req.ip,
    );
    res.status(200).json(formatSuccessResponse(null, "Category deleted successfully"));
  } catch (error) {
    next(error);
  }
}

export async function getPublicCategoriesHandler(
  _req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const categories = await adminService.listPublicCategories();
    res
      .status(200)
      .json(formatSuccessResponse(categories, "Categories retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function getVideoReportsHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await adminService.getVideoReports(req.query as any);
    res
      .status(200)
      .json(
        formatSuccessResponse(
          result.reports,
          "Video reports retrieved",
          result.pagination,
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function resolveVideoReportHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const resolved = await adminService.resolveVideoReport(
      req.params.id,
      req.body,
      req.user?.id,
      req.ip,
    );
    res
      .status(200)
      .json(formatSuccessResponse(resolved, "Report resolved successfully"));
  } catch (error) {
    next(error);
  }
}

// Avatar Configuration Handlers
export async function getAvatarsHandler(
  _req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const avatars = await avatarService.getAllAvatars();
    res.status(200).json(formatSuccessResponse(avatars, "Avatars retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function getPublicAvatarsHandler(
  _req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const avatars = await avatarService.getActiveAvatars();
    res.status(200).json(formatSuccessResponse(avatars, "Active avatars retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function createAvatarHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const created = await avatarService.createAvatar(req.body);
    res.status(201).json(formatSuccessResponse(created, "Avatar created successfully"));
  } catch (error) {
    next(error);
  }
}

export async function updateAvatarHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const updated = await avatarService.updateAvatar(req.params.id, req.body);
    res.status(200).json(formatSuccessResponse(updated, "Avatar updated successfully"));
  } catch (error) {
    next(error);
  }
}

export async function deleteAvatarHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await avatarService.deleteAvatar(req.params.id);
    res.status(200).json(formatSuccessResponse(result, "Avatar deleted successfully"));
  } catch (error) {
    next(error);
  }
}

export async function updateCreatorHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const updated = await adminService.updateCreator(req.params.id, req.body);
    res.status(200).json(formatSuccessResponse(updated, "Creator updated successfully"));
  } catch (error) {
    next(error);
  }
}

export async function updateUserHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const updated = await adminService.updateUser(
      req.params.id,
      req.body,
      req.user?.id,
      req.ip,
    );
    res.status(200).json(formatSuccessResponse(updated, "User updated successfully"));
  } catch (error) {
    next(error);
  }
}

export async function updateVideoHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const updated = await adminService.updateVideo(
      req.params.id,
      req.body,
      req.user?.id,
      req.ip,
    );
    res.status(200).json(formatSuccessResponse(updated, "Video updated successfully"));
  } catch (error) {
    next(error);
  }
}

export async function getAuditLogsHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await auditService.listAuditLogs({
      page: req.query.page ? parseInt(req.query.page as string, 10) : 1,
      limit: req.query.limit ? parseInt(req.query.limit as string, 10) : 20,
      adminId: req.query.adminId as string,
      action: req.query.action as string,
      targetType: req.query.targetType as string,
      targetId: req.query.targetId as string,
      search: req.query.search as string,
      startDate: req.query.startDate as string,
      endDate: req.query.endDate as string,
    });
    res
      .status(200)
      .json(
        formatSuccessResponse(
          result.auditLogs,
          "Audit logs retrieved successfully",
          result.pagination,
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function getAuditLogByIdHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const log = await auditService.getAuditLogById(req.params.id);
    res.status(200).json(formatSuccessResponse(log, "Audit log retrieved successfully"));
  } catch (error) {
    next(error);
  }
}

export async function getSubscriptionPlansHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const plans = await adminService.listSubscriptionPlans();
    res
      .status(200)
      .json(formatSuccessResponse(plans, "Subscription plans retrieved successfully"));
  } catch (error) {
    next(error);
  }
}

export async function updateSubscriptionPlanHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const updated = await adminService.updateSubscriptionPlan(
      req.params.id,
      req.body,
      req.user?.id,
      req.ip,
    );
    res
      .status(200)
      .json(formatSuccessResponse(updated, "Subscription plan updated successfully"));
  } catch (error) {
    next(error);
  }
}

export async function getPaymentSettingsHandler(
  _req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const settings = await paymentAccountsService.getPaymentSettings();
    res
      .status(200)
      .json(formatSuccessResponse(settings, "Payment account settings retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function updatePaymentSettingsHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const {
      telebirrAccount,
      telebirrAccountName,
      telebirrLogoUrl,
      cbeAccount,
      cbeAccountName,
      cbeLogoUrl,
      internationalAccounts,
    } = req.body || {};
    const updated = await paymentAccountsService.updatePaymentSettings(
      {
        telebirrAccount,
        telebirrAccountName,
        telebirrLogoUrl,
        cbeAccount,
        cbeAccountName,
        cbeLogoUrl,
        internationalAccounts,
      },
      req.user?.id,
      req.ip,
    );
    res
      .status(200)
      .json(formatSuccessResponse(updated, "Payment account settings updated successfully"));
  } catch (error) {
    next(error);
  }
}

export async function getPaymentReceiptsHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await adminService.listPaymentReceipts({
      status: req.query.status as string | undefined,
      provider: req.query.provider as string | undefined,
      page: req.query.page ? Number(req.query.page) : undefined,
      limit: req.query.limit ? Number(req.query.limit) : undefined,
    });
    res
      .status(200)
      .json(
        formatSuccessResponse(
          result.items,
          "Uploaded payment receipts retrieved successfully",
          result.meta,
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function approvePaymentReceiptHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await adminService.approvePaymentReceipt(
      req.params.id,
      req.user?.id,
      req.ip,
    );
    res
      .status(200)
      .json(formatSuccessResponse(result, "Payment receipt approved and subscription activated"));
  } catch (error) {
    next(error);
  }
}

export async function rejectPaymentReceiptHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const reason = (req.body?.reason as string) || "";
    const result = await adminService.rejectPaymentReceipt(
      req.params.id,
      reason,
      req.user?.id,
      req.ip,
    );
    res
      .status(200)
      .json(formatSuccessResponse(result, "Payment receipt rejected"));
  } catch (error) {
    next(error);
  }
}
