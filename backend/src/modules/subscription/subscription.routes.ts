import { Router } from "express";
import * as subscriptionController from "./subscription.controller";
import { authenticate } from "../../middlewares/auth.middleware";

const router = Router();

// Public plans catalog, payment receiving accounts & admin updates
router.get("/plans", subscriptionController.getPlans);
router.get("/payment-accounts", subscriptionController.getPaymentAccounts);
router.put("/plans/:id", subscriptionController.updatePlan);

// Authenticated parent routes
router.use(authenticate);
// router.post("/checkout", subscriptionController.createCheckout); // Legacy Chapa/Stripe checkout
router.post("/verify-receipt", subscriptionController.verifyReceiptPayment);
router.get("/me", subscriptionController.getMySubscription);
router.post("/cancel", subscriptionController.cancelSubscription);

export const subscriptionRoutes = router;
