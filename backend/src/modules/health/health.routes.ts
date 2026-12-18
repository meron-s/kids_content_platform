import { Router } from "express";
import { check } from "./health.controller";

const router = Router();

router.get("/", check);

export const healthRoutes = router;
