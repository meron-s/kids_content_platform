import { Router } from "express";
import * as paymentController from "./payment.controller";

const router = Router();

// Direct verification endpoint for mobile
router.get("/verify/:reference", paymentController.verifyPayment);

// Real payment return landing pages
router.get("/success", paymentController.renderPaymentSuccessPage);
router.get("/cancel", paymentController.renderPaymentCancelPage);

// Server-to-server webhook endpoints
router.post("/webhook/:provider", paymentController.handleWebhook);

export const paymentRoutes = router;
