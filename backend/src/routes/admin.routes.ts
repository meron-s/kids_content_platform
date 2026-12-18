import { Router } from "express";
import { adminModuleRoutes } from "../modules/admin/admin.routes";

const router = Router();

router.use("/", adminModuleRoutes);

export const adminRoutes = router;
