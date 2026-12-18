import { Request, Response, NextFunction } from "express";
import jwt from "jsonwebtoken";
import { env } from "../config/env";
import {
  UnauthorizedError,
  ForbiddenError,
  BadRequestError,
  NotFoundError,
} from "../errors/app-error";
import { prisma } from "../config/database";
import bcrypt from "bcryptjs";
import { logger } from "../utils/logger";

export interface AuthenticatedUser {
  id: string;
  role: string;
}

export interface VerifiedChildProfile {
  id: string;
  parentId: string;
  nickname: string;
  avatarUrl?: string | null;
  ageBand: string;
  languagePref: string;
  dailyLimitMin?: number | null;
  bedtimeStart?: string | null;
  bedtimeEnd?: string | null;
  blockedCategoryIds?: string[];
  blockedVideoIds?: string[];
}

declare global {
  namespace Express {
    interface Request {
      user?: AuthenticatedUser;
      childProfileId?: string;
      childProfile?: VerifiedChildProfile;
    }
  }
}

interface JwtPayload {
  sub: string;
  role: string;
  iat: number;
  exp: number;
}

export const authenticate = (
  req: Request,
  res: Response,
  next: NextFunction,
): void => {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    return next(
      new UnauthorizedError("Missing or malformed Authorization header"),
    );
  }

  const token = authHeader.split(" ")[1];
  try {
    const decoded = jwt.verify(token, env.JWT_SECRET) as JwtPayload;
    req.user = {
      id: decoded.sub,
      role: decoded.role,
    };

    const childId = req.headers["x-child-profile-id"] as string;
    if (childId) {
      req.childProfileId = childId;
    }

    next();
  } catch {
    next(new UnauthorizedError("Invalid or expired authentication token"));
  }
};

export const optionalAuthenticate = (
  req: Request,
  res: Response,
  next: NextFunction,
): void => {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    return next();
  }

  const token = authHeader.split(" ")[1];
  try {
    const decoded = jwt.verify(token, env.JWT_SECRET) as JwtPayload;
    req.user = {
      id: decoded.sub,
      role: decoded.role,
    };

    const childId = req.headers["x-child-profile-id"] as string;
    if (childId) {
      req.childProfileId = childId;
    }

    next();
  } catch {
    // Proceed as unauthenticated guest for public content
    next();
  }
};

export const requireRoles = (...allowedRoles: string[]) => {
  return (req: Request, res: Response, next: NextFunction): void => {
    if (!req.user) {
      return next(new UnauthorizedError("Authentication required"));
    }

    if (!allowedRoles.includes(req.user.role)) {
      return next(
        new ForbiddenError(
          "You do not have permission to access this resource",
        ),
      );
    }

    next();
  };
};

export const requireParentPin = async (
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> => {
  if (!req.user) {
    return next(new UnauthorizedError("Authentication required"));
  }

  const pin =
    req.body?.parentPin ||
    req.body?.pin ||
    (req.headers["x-parent-pin"] as string);
  if (!pin) {
    return next(
      new BadRequestError("Parent PIN is required in request body (parentPin)"),
    );
  }

  try {
    const parentProfile = await prisma.parentProfile.findUnique({
      where: { userId: req.user.id },
      select: { parentPinHash: true },
    });

    if (!parentProfile || !parentProfile.parentPinHash) {
      return next(
        new BadRequestError("Parent PIN has not been set for this account"),
      );
    }

    const isValid = await bcrypt.compare(pin, parentProfile.parentPinHash);
    if (!isValid) {
      return next(new BadRequestError("Invalid Parent PIN"));
    }

    next();
  } catch (error) {
    next(error);
  }
};

export const requireChildProfile = async (
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> => {
  if (!req.user) {
    return next(new UnauthorizedError("Authentication required"));
  }

  const childId =
    (req.headers["x-child-profile-id"] as string) ||
    (req.headers["x-child-id"] as string) ||
    req.childProfileId;
  if (!childId) {
    return next(
      new BadRequestError(
        "Active child profile context is required. Please provide x-child-profile-id header.",
      ),
    );
  }

  try {
    const child = await prisma.childProfile.findUnique({
      where: { id: childId },
      include: {
        parent: {
          select: { userId: true },
        },
      },
    });

    if (!child || !child.isActive) {
      return next(new NotFoundError("Child profile not found or inactive"));
    }

    if (
      child.parent.userId !== req.user.id &&
      req.user.role !== "ADMIN" &&
      req.user.role !== "SUPER_ADMIN"
    ) {
      return next(
        new ForbiddenError(
          "You do not have permission to access or view content for this child profile",
        ),
      );
    }

    req.childProfile = {
      id: child.id,
      parentId: child.parentId,
      nickname: child.nickname,
      avatarUrl: child.avatarUrl,
      ageBand: child.ageBand,
      languagePref: child.languagePref,
      dailyLimitMin: child.dailyLimitMin,
      bedtimeStart: child.bedtimeStart,
      bedtimeEnd: child.bedtimeEnd,
      blockedCategoryIds: child.blockedCategoryIds,
      blockedVideoIds: child.blockedVideoIds,
    };
    req.childProfileId = child.id;

    next();
  } catch (error) {
    next(error);
  }
};

export const optionalChildProfile = async (
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> => {
  const childId =
    (req.headers["x-child-profile-id"] as string) ||
    (req.headers["x-child-id"] as string) ||
    req.childProfileId;
  if (!childId) {
    return next();
  }

  try {
    const child = await prisma.childProfile.findUnique({
      where: { id: childId },
      include: {
        parent: {
          select: { userId: true },
        },
      },
    });

    if (child && child.isActive) {
      if (
        !req.user ||
        child.parent.userId === req.user.id ||
        req.user.role === "ADMIN" ||
        req.user.role === "SUPER_ADMIN"
      ) {
        req.childProfile = {
          id: child.id,
          parentId: child.parentId,
          nickname: child.nickname,
          avatarUrl: child.avatarUrl,
          ageBand: child.ageBand,
          languagePref: child.languagePref,
          dailyLimitMin: child.dailyLimitMin,
          bedtimeStart: child.bedtimeStart,
          bedtimeEnd: child.bedtimeEnd,
          blockedCategoryIds: child.blockedCategoryIds,
          blockedVideoIds: child.blockedVideoIds,
        };
        req.childProfileId = child.id;
      }
    }
  } catch (error) {
    logger.warn(`Optional child profile resolution error: ${error}`);
  }

  return next();
};

