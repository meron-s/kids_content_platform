import { Request, Response, NextFunction } from "express";
import * as authService from "./auth.service";
import { formatSuccessResponse } from "../../utils/response";
import { prisma } from "../../config/database";
import { NotFoundError, ForbiddenError } from "../../errors/app-error";

const ADMIN_ROLES = new Set(["ADMIN", "SUPER_ADMIN", "MODERATOR"]);

function assertMobileAllowed(req: Request, role: string) {
  const isMobileRoute =
    req.originalUrl.includes("/mobile/") || req.baseUrl.includes("/mobile");
  if (isMobileRoute && ADMIN_ROLES.has(role)) {
    throw new ForbiddenError(
      "Administrator accounts cannot sign in on the mobile app. Please use the Admin web portal.",
    );
  }
}

export async function register(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await authService.registerParent(req.body);
    res
      .status(201)
      .json(
        formatSuccessResponse(
          result,
          "Parent account registered successfully. Please verify your phone or email.",
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function registerCreator(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await authService.registerCreator(req.body);
    res
      .status(201)
      .json(
        formatSuccessResponse(
          result,
          "Creator account registered successfully.",
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function login(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const deviceInfo = req.headers["user-agent"];
    const result = await authService.login({
      identifier: req.body.identifier,
      password: req.body.password,
      deviceInfo,
    });
    assertMobileAllowed(req, result.user.role);
    res.status(200).json(formatSuccessResponse(result, "Login successful"));
  } catch (error) {
    next(error);
  }
}

export async function refresh(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const deviceInfo = req.headers["user-agent"];
    const result = await authService.refreshTokens(
      req.body.refreshToken,
      deviceInfo,
    );
    res
      .status(200)
      .json(formatSuccessResponse(result, "Tokens refreshed successfully"));
  } catch (error) {
    next(error);
  }
}

export async function verifyPhone(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await authService.verifyPhone(req.body.phone, req.body.code);
    res
      .status(200)
      .json(formatSuccessResponse(result, "Phone verified successfully"));
  } catch (error) {
    next(error);
  }
}

export async function verifyEmail(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await authService.verifyEmail(req.body.email, req.body.code);
    res
      .status(200)
      .json(formatSuccessResponse(result, "Email verified successfully"));
  } catch (error) {
    next(error);
  }
}

export async function forgotPassword(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await authService.forgotPassword(req.body.identifier);
    res.status(200).json(formatSuccessResponse(result, result.message));
  } catch (error) {
    next(error);
  }
}

export async function resetPassword(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await authService.resetPassword(
      req.body.identifier,
      req.body.code,
      req.body.newPassword,
    );
    res.status(200).json(formatSuccessResponse(result, result.message));
  } catch (error) {
    next(error);
  }
}

export async function getMe(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const user = await prisma.user.findUnique({
      where: { id: req.user!.id },
      select: {
        id: true,
        email: true,
        phone: true,
        role: true,
        status: true,
        createdAt: true,
        parentProfile: {
          select: {
            id: true,
            userId: true,
            fullName: true,
            avatarUrl: true,
            preferredLang: true,
            createdAt: true,
            updatedAt: true,
            children: {
              where: { isActive: true },
              select: {
                id: true,
                nickname: true,
                avatarUrl: true,
                ageBand: true,
                languagePref: true,
                dailyLimitMin: true,
                bedtimeStart: true,
                bedtimeEnd: true,
              },
            },
          },
        },
        creatorProfile: true,
      },
    });

    if (!user) throw new NotFoundError("User not found");
    assertMobileAllowed(req, user.role);

    res.status(200).json(formatSuccessResponse(user, "Current user profile"));
  } catch (error) {
    next(error);
  }
}

export async function logout(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await authService.logout(
      req.user!.id,
      req.body?.refreshToken,
    );
    res
      .status(200)
      .json(formatSuccessResponse(result, "Logged out successfully"));
  } catch (error) {
    next(error);
  }
}

export async function verifyParentPin(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await authService.verifyParentPin(
      req.user!.id,
      req.body.pin,
    );
    res
      .status(200)
      .json(formatSuccessResponse(result, "Parent PIN verified successfully"));
  } catch (error) {
    next(error);
  }
}
