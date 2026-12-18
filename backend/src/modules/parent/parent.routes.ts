import { Router } from "express";
import * as parentController from "./parent.controller";
import {
  authenticate,
  requireRoles,
  requireParentPin,
} from "../../middlewares/auth.middleware";
import { validate } from "../../middlewares/validate.middleware";
import {
  updateParentProfileSchema,
  createChildProfileSchema,
  updateChildProfileSchema,
  deleteChildProfileSchema,
  setParentPinSchema,
  changeParentPinSchema,
  resetParentPinSchema,
  uploadAvatarSchema,
} from "./parent.schema";

const router = Router();

// Public route to serve uploaded avatar images
router.get("/avatars/:fileName", parentController.getAvatarHandler);

router.use(authenticate, requireRoles("PARENT", "ADMIN", "SUPER_ADMIN"));

router.get("/profile", parentController.getProfile);
router.put(
  "/profile",
  validate(updateParentProfileSchema),
  parentController.updateProfile,
);
router.post(
  "/avatar",
  validate(uploadAvatarSchema),
  parentController.uploadAvatarHandler,
);

router.get("/children", parentController.listChildren);
router.post(
  "/children",
  validate(createChildProfileSchema),
  parentController.createChild,
);
router.put(
  "/children/:id",
  validate(updateChildProfileSchema),
  parentController.updateChild,
);
router.delete(
  "/children/:id",
  validate(deleteChildProfileSchema),
  requireParentPin,
  parentController.deleteChild,
);
router.get(
  "/children/:id/history",
  parentController.getChildHistoryHandler,
);
router.get(
  "/children/:id/controls",
  parentController.getChildControls,
);
router.put(
  "/children/:id/controls",
  parentController.updateChildControls,
);
router.post(
  "/children/:id/controls/bonus",
  parentController.grantBonusScreenTime,
);

router.post(
  "/pin",
  validate(setParentPinSchema),
  parentController.setPinHandler,
);
router.put(
  "/pin",
  validate(changeParentPinSchema),
  parentController.changePinHandler,
);
router.post(
  "/pin/reset",
  validate(resetParentPinSchema),
  parentController.resetPinHandler,
);

export const parentRoutes = router;
