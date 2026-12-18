import { Router } from "express";
import * as shopController from "./shop.controller";
import { authenticate } from "../../middlewares/auth.middleware";

const router = Router();

// Public product catalog
router.get("/products", shopController.listProductsHandler);
router.get("/products/:id", shopController.getProductHandler);

// Authenticated parent routes
router.post("/verify-pin", authenticate, shopController.verifyPinHandler);
router.post("/checkout", authenticate, shopController.initiatePurchaseHandler);
router.get("/purchases", authenticate, shopController.listPurchasesHandler);

export const shopRoutes = router;
