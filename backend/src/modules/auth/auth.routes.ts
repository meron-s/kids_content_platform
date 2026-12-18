import { Router } from "express";
import * as authController from "./auth.controller";
import { validate } from "../../middlewares/validate.middleware";
import { authenticate } from "../../middlewares/auth.middleware";
import {
  authRateLimiter,
  otpAndPinRateLimiter,
} from "../../middlewares/rate-limit.middleware";
import {
  registerParentSchema,
  registerCreatorSchema,
  loginSchema,
  verifyPhoneSchema,
  verifyEmailSchema,
  forgotPasswordSchema,
  resetPasswordSchema,
  refreshTokenSchema,
  verifyParentPinSchema,
} from "./auth.schema";

const router = Router();

router.post(
  "/register",
  validate(registerParentSchema),
  authController.register,
);
router.post(
  "/register-creator",
  validate(registerCreatorSchema),
  authController.registerCreator,
);
router.post(
  "/login",
  // authRateLimiter,
  validate(loginSchema),
  authController.login,
);
router.post("/refresh", validate(refreshTokenSchema), authController.refresh);
router.post(
  "/verify-phone",
  otpAndPinRateLimiter,
  validate(verifyPhoneSchema),
  authController.verifyPhone,
);
router.post(
  "/verify-email",
  otpAndPinRateLimiter,
  validate(verifyEmailSchema),
  authController.verifyEmail,
);
router.post(
  "/forgot-password",
  authRateLimiter,
  validate(forgotPasswordSchema),
  authController.forgotPassword,
);
router.post(
  "/reset-password",
  authRateLimiter,
  validate(resetPasswordSchema),
  authController.resetPassword,
);

router.use(authenticate);
router.get("/me", authController.getMe);
router.post("/logout", authController.logout);
router.post(
  "/verify-pin",
  validate(verifyParentPinSchema),
  authController.verifyParentPin,
);

export const authRoutes = router;
