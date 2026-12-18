import bcrypt from "bcryptjs";
import crypto from "crypto";
import jwt from "jsonwebtoken";
import { prisma } from "../../config/database";
import { env } from "../../config/env";
import * as verificationService from "../creator/verification.service";
import { notifyAdmins } from "../notification/notification.service";
import {
  BadRequestError,
  UnauthorizedError,
  ConflictError,
  NotFoundError,
} from "../../errors/app-error";
import {
  RegisterParentInput,
  RegisterCreatorInput,
  LoginInput,
  AuthTokens,
} from "./auth.types";

const REFRESH_TOKEN_DAYS = 30;
const ADMIN_ROLES = new Set(["ADMIN", "SUPER_ADMIN", "MODERATOR"]);
const ADMIN_JWT_EXPIRES_IN = "8h";

function generateAccessToken(userId: string, role: string): string {
  const expiresIn = ADMIN_ROLES.has(role)
    ? ADMIN_JWT_EXPIRES_IN
    : env.JWT_EXPIRES_IN || "15m";
  return jwt.sign({ sub: userId, role }, env.JWT_SECRET, {
    expiresIn: expiresIn as jwt.SignOptions["expiresIn"],
  });
}

async function createRefreshToken(
  userId: string,
  deviceInfo?: string,
): Promise<string> {
  const rawToken = crypto.randomBytes(40).toString("hex");
  const tokenHash = crypto.createHash("sha256").update(rawToken).digest("hex");

  const expiresAt = new Date();
  expiresAt.setDate(expiresAt.getDate() + REFRESH_TOKEN_DAYS);

  await prisma.refreshToken.create({
    data: {
      userId,
      tokenHash,
      deviceInfo: deviceInfo || null,
      expiresAt,
    },
  });

  return rawToken;
}

export function normalizePhoneNumber(rawPhone?: string | null): string | null {
  if (!rawPhone) return null;
  let phone = rawPhone.trim().replace(/[\s\-\(\)]/g, "");
  if (!phone) return null;

  if (phone.startsWith("09") || phone.startsWith("07")) {
    return "+251" + phone.slice(1);
  }
  if (phone.startsWith("2519") || phone.startsWith("2517")) {
    return "+" + phone;
  }
  return phone;
}

export function getPossibleIdentifiers(raw: string): string[] {
  const rawIdentifier = raw.trim();
  const cleaned = rawIdentifier.replace(/[\s\-\(\)]/g, "");
  const set = new Set<string>([rawIdentifier, cleaned]);
  const norm = normalizePhoneNumber(cleaned);
  if (norm) {
    set.add(norm);
    if (norm.startsWith("+251")) {
      set.add("0" + norm.slice(4));
      set.add(norm.slice(1));
    }
  }
  return Array.from(set);
}

export async function registerParent(data: RegisterParentInput) {
  const email = data.email?.trim() || null;
  const phone = normalizePhoneNumber(data.phone);

  if (email) {
    const existingEmail = await prisma.user.findUnique({
      where: { email },
    });
    if (existingEmail)
      throw new ConflictError("Email address is already in use");
  }

  if (phone) {
    const existingPhone = await prisma.user.findUnique({
      where: { phone },
    });
    if (existingPhone)
      throw new ConflictError("Phone number is already in use");
  }

  const passwordHash = await bcrypt.hash(data.password, 12);
  const effectivePin =
    data.parentPin || (/^\d{4}$/.test(data.password) ? data.password : undefined);
  const parentPinHash = effectivePin
    ? await bcrypt.hash(effectivePin, 10)
    : null;

  const result = await prisma.$transaction(async (tx) => {
    const user = await tx.user.create({
      data: {
        email,
        phone,
        passwordHash,
        role: "PARENT",
        status: "ACTIVE",
      },
    });

    const parentProfile = await tx.parentProfile.create({
      data: {
        userId: user.id,
        fullName: data.fullName,
        parentPinHash,
        preferredLang: data.preferredLang || "am",
      },
    });

    let createdChild: any = null;
    if (data.childNickname && data.childNickname.trim().length > 0) {
      createdChild = await tx.childProfile.create({
        data: {
          parentId: parentProfile.id,
          nickname: data.childNickname.trim(),
          avatarUrl: data.childAvatarUrl?.trim() || null,
          ageBand: (data.childAgeBand as any) || "PRESCHOOL",
          dailyLimitMin: data.dailyLimitMin ?? null,
          languagePref: data.preferredLang || "am",
          isActive: true,
        },
      });
    }

    return { user, parentProfile, createdChild };
  });

  const otp = Math.floor(100000 + Math.random() * 900000).toString();
  const codeHash = crypto.createHash("sha256").update(otp).digest("hex");

  await prisma.verificationCode.create({
    data: {
      userId: result.user.id,
      codeHash,
      type: phone ? "PHONE_OTP" : "EMAIL_VERIFY",
      expiresAt: new Date(Date.now() + 10 * 60 * 1000),
    },
  });

  const accessToken = generateAccessToken(result.user.id, result.user.role);
  const refreshToken = await createRefreshToken(result.user.id, "mobile");

  return {
    tokens: {
      accessToken,
      refreshToken,
      expiresIn: 900,
    },
    user: {
      id: result.user.id,
      role: result.user.role,
      status: result.user.status,
      email: result.user.email,
      phone: result.user.phone,
    },
    parentProfile: {
      id: result.parentProfile.id,
      userId: result.parentProfile.userId,
      fullName: result.parentProfile.fullName,
      preferredLang: result.parentProfile.preferredLang,
      hasParentPin: Boolean(result.parentProfile.parentPinHash),
      children: result.createdChild ? [result.createdChild] : [],
      createdAt: result.parentProfile.createdAt,
      updatedAt: result.parentProfile.updatedAt,
    },
    devVerificationCode: env.NODE_ENV === "development" ? otp : undefined,
  };
}

export async function registerCreator(data: RegisterCreatorInput) {
  const email = data.email.trim();
  const phone = normalizePhoneNumber(data.phone);

  const existingEmail = await prisma.user.findUnique({
    where: { email },
  });
  if (existingEmail) throw new ConflictError("Email address is already in use");

  if (phone) {
    const existingPhone = await prisma.user.findUnique({
      where: { phone },
    });
    if (existingPhone)
      throw new ConflictError("Phone number is already in use");
  }

  const passwordHash = await bcrypt.hash(data.password, 12);

  const result = await prisma.$transaction(async (tx) => {
    const user = await tx.user.create({
      data: {
        email,
        phone,
        passwordHash,
        role: "CREATOR",
        status: "ACTIVE",
      },
    });

    const normalizedPaymentPref =
      data.paymentPref === "CBE" || data.paymentPref === "CBE_BIRR"
        ? "CBE_BIRR"
        : "TELEBIRR";

    const telebirrAccountName =
      (data as any).telebirrAccountName?.trim() ||
      (normalizedPaymentPref === "TELEBIRR" ? (data as any).paymentName?.trim() : null) ||
      null;
    const cbeAccountName =
      (data as any).cbeAccountName?.trim() ||
      (normalizedPaymentPref === "CBE_BIRR" ? (data as any).paymentName?.trim() : null) ||
      null;
    const primaryHolderName =
      normalizedPaymentPref === "CBE_BIRR"
        ? cbeAccountName || (data as any).paymentName?.trim() || telebirrAccountName || data.displayName
        : telebirrAccountName || (data as any).paymentName?.trim() || cbeAccountName || data.displayName;

    const creatorProfile = await tx.creatorProfile.create({
      data: {
        userId: user.id,
        displayName: data.displayName,
        bio: data.bio || null,
        country: data.country || "ET",
        paymentPref: normalizedPaymentPref,
        paymentAccount: (data as any).paymentAccount || null,
        paymentPhone: (data as any).paymentPhone || phone,
        paymentName: primaryHolderName,
        telebirrAccountName,
        cbeAccountName,
        status: "APPROVED", // National ID & manual approval skipped: verified by default
      },
    });

    return { user, creatorProfile };
  });

  /* National ID KYC upload & manual creator approval flow commented out
  if (data.kycMediaData && data.kycMediaData.trim().length > 0) {
    await verificationService.saveCreatorKycDocument(result.creatorProfile.id, {
      documentType: (data.kycDocumentType as any) || "NATIONAL_ID",
      mediaData: data.kycMediaData,
      contentType: data.kycContentType || undefined,
    });
  }

  await notifyAdmins({
    title: "New Creator Verification Needed",
    message: data.kycMediaData
      ? `${data.displayName} registered with KYC document awaiting review.`
      : `${data.displayName} registered as a creator and requires admin verification.`,
    type: "CREATOR_KYC",
    entityType: "CreatorProfile",
    entityId: result.creatorProfile.id,
  });
  */

  const accessToken = generateAccessToken(result.user.id, result.user.role);
  const refreshToken = await createRefreshToken(result.user.id, "mobile");

  return {
    tokens: {
      accessToken,
      refreshToken,
      expiresIn: 900,
    },
    user: {
      id: result.user.id,
      role: result.user.role,
      status: result.user.status,
      email: result.user.email,
      phone: result.user.phone,
    },
    creatorProfile: result.creatorProfile,
  };
}

export async function login(data: LoginInput) {
  const identifiers = getPossibleIdentifiers(data.identifier);
  const user = await prisma.user.findFirst({
    where: {
      OR: [
        { email: { in: identifiers, mode: "insensitive" } },
        { phone: { in: identifiers } },
      ],
    },
    include: {
      parentProfile: {
        include: {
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

  if (!user) {
    throw new UnauthorizedError("Invalid login credentials");
  }

  const isPasswordValid = await bcrypt.compare(
    data.password,
    user.passwordHash,
  );
  if (!isPasswordValid) {
    throw new UnauthorizedError("Invalid login credentials");
  }

  if (user.status === "SUSPENDED") {
    throw new UnauthorizedError(
      "Your account has been suspended. Please contact support.",
    );
  }

  const accessToken = generateAccessToken(user.id, user.role);
  const refreshToken = await createRefreshToken(user.id, data.deviceInfo);

  const safeParentProfile = user.parentProfile
    ? {
        id: user.parentProfile.id,
        userId: user.parentProfile.userId,
        fullName: user.parentProfile.fullName,
        avatarUrl: user.parentProfile.avatarUrl,
        preferredLang: user.parentProfile.preferredLang,
        hasParentPin: Boolean(user.parentProfile.parentPinHash),
        children: user.parentProfile.children,
        createdAt: user.parentProfile.createdAt,
        updatedAt: user.parentProfile.updatedAt,
      }
    : null;

  return {
    tokens: {
      accessToken,
      refreshToken,
      expiresIn: 900,
    },
    user: {
      id: user.id,
      role: user.role,
      status: user.status,
      email: user.email,
      phone: user.phone,
    },
    parentProfile: safeParentProfile,
    creatorProfile: user.creatorProfile,
  };
}

export async function refreshTokens(
  rawRefreshToken: string,
  deviceInfo?: string,
): Promise<AuthTokens> {
  const tokenHash = crypto
    .createHash("sha256")
    .update(rawRefreshToken)
    .digest("hex");

  const storedToken = await prisma.refreshToken.findUnique({
    where: { tokenHash },
    include: { user: true },
  });

  if (
    !storedToken ||
    storedToken.revokedAt ||
    storedToken.expiresAt < new Date()
  ) {
    throw new UnauthorizedError("Invalid or expired refresh token");
  }

  await prisma.refreshToken.update({
    where: { id: storedToken.id },
    data: { revokedAt: new Date() },
  });

  const accessToken = generateAccessToken(
    storedToken.user.id,
    storedToken.user.role,
  );
  const newRefreshToken = await createRefreshToken(
    storedToken.user.id,
    deviceInfo,
  );

  return {
    accessToken,
    refreshToken: newRefreshToken,
    expiresIn: 900,
  };
}

export async function verifyPhone(phone: string, code: string) {
  const phones = getPossibleIdentifiers(phone);
  const user = await prisma.user.findFirst({
    where: { phone: { in: phones } },
    include: { parentProfile: true },
  });

  if (!user) {
    throw new NotFoundError("User with this phone number was not found");
  }

  const codeHash = crypto.createHash("sha256").update(code).digest("hex");

  const validCode = await prisma.verificationCode.findFirst({
    where: {
      userId: user.id,
      codeHash,
      type: "PHONE_OTP",
      usedAt: null,
      expiresAt: { gt: new Date() },
    },
  });

  if (!validCode) {
    throw new BadRequestError("Invalid or expired verification code");
  }

  await prisma.$transaction([
    prisma.verificationCode.update({
      where: { id: validCode.id },
      data: { usedAt: new Date() },
    }),
    prisma.user.update({
      where: { id: user.id },
      data: {
        phoneVerifiedAt: new Date(),
        status: "ACTIVE",
      },
    }),
  ]);

  const accessToken = generateAccessToken(user.id, user.role);
  const refreshToken = await createRefreshToken(user.id);

  return {
    verified: true,
    tokens: {
      accessToken,
      refreshToken,
      expiresIn: 900,
    },
  };
}

export async function verifyEmail(email: string, code: string) {
  const user = await prisma.user.findUnique({ where: { email } });
  if (!user) throw new NotFoundError("User with this email not found");

  const codeHash = crypto.createHash("sha256").update(code).digest("hex");
  const validCode = await prisma.verificationCode.findFirst({
    where: {
      userId: user.id,
      codeHash,
      type: "EMAIL_VERIFY",
      usedAt: null,
      expiresAt: { gt: new Date() },
    },
  });

  if (!validCode)
    throw new BadRequestError("Invalid or expired verification code");

  await prisma.$transaction([
    prisma.verificationCode.update({
      where: { id: validCode.id },
      data: { usedAt: new Date() },
    }),
    prisma.user.update({
      where: { id: user.id },
      data: {
        emailVerifiedAt: new Date(),
        status: "ACTIVE",
      },
    }),
  ]);

  return { verified: true };
}

export async function forgotPassword(identifier: string) {
  const identifiers = getPossibleIdentifiers(identifier);
  const user = await prisma.user.findFirst({
    where: {
      OR: [
        { email: { in: identifiers, mode: "insensitive" } },
        { phone: { in: identifiers } },
      ],
    },
  });

  if (!user) {
    return { message: "If an account exists, a recovery code has been sent" };
  }

  const resetCode = Math.floor(100000 + Math.random() * 900000).toString();
  const codeHash = crypto.createHash("sha256").update(resetCode).digest("hex");

  await prisma.verificationCode.create({
    data: {
      userId: user.id,
      codeHash,
      type: "PASSWORD_RESET",
      expiresAt: new Date(Date.now() + 15 * 60 * 1000),
    },
  });

  return {
    message: "If an account exists, a recovery code has been sent",
    devResetCode: env.NODE_ENV === "development" ? resetCode : undefined,
  };
}

export async function resetPassword(
  identifier: string,
  code: string,
  newPassword: string,
) {
  const identifiers = getPossibleIdentifiers(identifier);
  const user = await prisma.user.findFirst({
    where: {
      OR: [
        { email: { in: identifiers, mode: "insensitive" } },
        { phone: { in: identifiers } },
      ],
    },
  });

  if (!user) throw new BadRequestError("Invalid reset request");

  const codeHash = crypto.createHash("sha256").update(code).digest("hex");
  const validCode = await prisma.verificationCode.findFirst({
    where: {
      userId: user.id,
      codeHash,
      type: "PASSWORD_RESET",
      usedAt: null,
      expiresAt: { gt: new Date() },
    },
  });

  if (!validCode) throw new BadRequestError("Invalid or expired reset code");

  const newPasswordHash = await bcrypt.hash(newPassword, 12);

  await prisma.$transaction([
    prisma.verificationCode.update({
      where: { id: validCode.id },
      data: { usedAt: new Date() },
    }),
    prisma.user.update({
      where: { id: user.id },
      data: { passwordHash: newPasswordHash },
    }),
    prisma.refreshToken.updateMany({
      where: { userId: user.id, revokedAt: null },
      data: { revokedAt: new Date() },
    }),
  ]);

  return { message: "Password has been reset successfully" };
}

export async function logout(userId: string, rawRefreshToken?: string) {
  if (rawRefreshToken) {
    const tokenHash = crypto
      .createHash("sha256")
      .update(rawRefreshToken)
      .digest("hex");
    await prisma.refreshToken.updateMany({
      where: { userId, tokenHash },
      data: { revokedAt: new Date() },
    });
  } else {
    await prisma.refreshToken.updateMany({
      where: { userId, revokedAt: null },
      data: { revokedAt: new Date() },
    });
  }

  return { message: "Logged out successfully" };
}

export async function verifyParentPin(userId: string, pin: string) {
  const parentProfile = await prisma.parentProfile.findUnique({
    where: { userId },
  });

  if (!parentProfile || !parentProfile.parentPinHash) {
    throw new BadRequestError("Parent PIN is not configured on this account");
  }

  const isValid = await bcrypt.compare(pin, parentProfile.parentPinHash);
  if (!isValid) {
    throw new BadRequestError("Incorrect Parent PIN");
  }

  return { verified: true };
}
