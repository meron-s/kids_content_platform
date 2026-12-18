import { Request, Response, NextFunction } from "express";
import * as verificationService from "./verification.service";
import { formatSuccessResponse } from "../../utils/response";

export async function getVerificationStatus(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const status = await verificationService.getVerificationStatus(req.user!.id);
    res.status(200).json(formatSuccessResponse(status));
  } catch (error) {
    next(error);
  }
}

export async function uploadDocument(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const { documentType, mediaData, contentType } = req.body;
    const result = await verificationService.uploadDocument(req.user!.id, {
      documentType,
      mediaData,
      contentType,
    });
    res.status(201).json(formatSuccessResponse(result, result.message));
  } catch (error) {
    next(error);
  }
}

export async function deleteDocument(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const documentId = req.params.id as string;
    const result = await verificationService.deleteDocument(req.user!.id, documentId);
    res.status(200).json(formatSuccessResponse(result, result.message));
  } catch (error) {
    next(error);
  }
}

export async function submitVerification(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const result = await verificationService.submitVerification(req.user!.id);
    res.status(200).json(formatSuccessResponse(result, result.message));
  } catch (error) {
    next(error);
  }
}
