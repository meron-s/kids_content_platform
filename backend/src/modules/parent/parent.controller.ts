import { Request, Response, NextFunction } from "express";
import * as parentService from "./parent.service";
import * as parentalControlService from "./parental-control.service";
import * as storageService from "../../services/storage.service";
import { formatSuccessResponse } from "../../utils/response";

export async function getProfile(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const profile = await parentService.getProfile(req.user!.id);
    res
      .status(200)
      .json(formatSuccessResponse(profile, "Parent profile retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function updateProfile(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const updated = await parentService.updateProfile(req.user!.id, req.body);
    res
      .status(200)
      .json(formatSuccessResponse(updated, "Parent profile updated"));
  } catch (error) {
    next(error);
  }
}

export async function listChildren(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const children = await parentService.listChildren(req.user!.id);
    res
      .status(200)
      .json(formatSuccessResponse(children, "Child profiles retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function createChild(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const child = await parentService.createChild(req.user!.id, req.body);
    res
      .status(201)
      .json(formatSuccessResponse(child, "Child profile created successfully"));
  } catch (error) {
    next(error);
  }
}

export async function updateChild(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const updated = await parentService.updateChild(
      req.user!.id,
      req.params.id,
      req.body,
    );
    res
      .status(200)
      .json(formatSuccessResponse(updated, "Child profile updated"));
  } catch (error) {
    next(error);
  }
}

export async function deleteChild(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    await parentService.deleteChild(req.user!.id, req.params.id);
    res.status(200).json(formatSuccessResponse(null, "Child profile deleted"));
  } catch (error) {
    next(error);
  }
}

export async function setPinHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await parentService.setPin(req.user!.id, req.body.pin);
    res.status(200).json(formatSuccessResponse(result, result.message));
  } catch (error) {
    next(error);
  }
}

export async function changePinHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await parentService.changePin(
      req.user!.id,
      req.body.currentPin,
      req.body.newPin,
    );
    res.status(200).json(formatSuccessResponse(result, result.message));
  } catch (error) {
    next(error);
  }
}

export async function resetPinHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await parentService.resetPinWithPassword(
      req.user!.id,
      req.body.password,
      req.body.newPin,
    );
    res.status(200).json(formatSuccessResponse(result, result.message));
  } catch (error) {
    next(error);
  }
}

export async function getChildHistoryHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const history = await parentService.getChildHistory(
      req.user!.id,
      req.params.id,
    );
    res
      .status(200)
      .json(
        formatSuccessResponse(
          history,
          "Child watch history retrieved successfully",
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function uploadAvatarHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await parentService.uploadAvatar(req.user!.id, req.body);
    res
      .status(200)
      .json(formatSuccessResponse(result, "Avatar uploaded successfully"));
  } catch (error) {
    next(error);
  }
}

export async function getAvatarHandler(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const fileName = req.params.fileName;
    const storageKey = `avatars/${fileName}`;

    try {
      const s3Res = await storageService.getObjectStream(storageKey);
      res.setHeader("Content-Type", s3Res.ContentType || "image/jpeg");
      res.setHeader("Cache-Control", "public, max-age=86400");
      if (s3Res.Body) {
        return (s3Res.Body as any).pipe(res);
      }
    } catch {
      // MinIO object not found
    }

    res.status(404).json({ error: "Avatar image not found" });
  } catch (error) {
    next(error);
  }
}

export async function getChildControls(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    await parentService.verifyChildOwnership(req.user!.id, req.params.id);
    const controls = await parentalControlService.getChildControlsSummary(
      req.params.id,
    );
    res
      .status(200)
      .json(formatSuccessResponse(controls, "Child controls retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function updateChildControls(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    await parentService.verifyChildOwnership(req.user!.id, req.params.id);
    const updated = await parentalControlService.updateChildControls(
      req.params.id,
      req.body,
    );
    res
      .status(200)
      .json(formatSuccessResponse(updated, "Child controls updated"));
  } catch (error) {
    next(error);
  }
}

export async function grantBonusScreenTime(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    await parentService.verifyChildOwnership(req.user!.id, req.params.id);
    const bonusMin = Number(req.body.bonusMin) || 15;
    const updated = await parentalControlService.grantBonusScreenTime(
      req.params.id,
      bonusMin,
    );
    res
      .status(200)
      .json(formatSuccessResponse(updated, `Granted ${bonusMin} bonus minutes`));
  } catch (error) {
    next(error);
  }
}



