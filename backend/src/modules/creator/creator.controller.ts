import { Request, Response, NextFunction } from "express";
import * as creatorService from "./creator.service";
import { formatSuccessResponse } from "../../utils/response";

export async function getProfile(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const profile = await creatorService.getProfile(req.user!.id);
    res
      .status(200)
      .json(formatSuccessResponse(profile, "Creator profile retrieved"));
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
    const updated = await creatorService.updateProfile(req.user!.id, req.body);
    res
      .status(200)
      .json(formatSuccessResponse(updated, "Creator profile updated"));
  } catch (error) {
    next(error);
  }
}

export async function uploadAvatar(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await creatorService.uploadCreatorMedia(
      req.user!.id,
      "avatar",
      {
        mediaData: req.body.avatarData || req.body.mediaData,
        contentType: req.body.contentType,
      },
    );
    res.status(200).json(formatSuccessResponse(result, result.message));
  } catch (error) {
    next(error);
  }
}

export async function uploadBanner(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await creatorService.uploadCreatorMedia(
      req.user!.id,
      "banner",
      {
        mediaData: req.body.bannerData || req.body.mediaData,
        contentType: req.body.contentType,
      },
    );
    res.status(200).json(formatSuccessResponse(result, result.message));
  } catch (error) {
    next(error);
  }
}

export async function getPublicChannel(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await creatorService.getPublicChannelDetails(
      req.params.id,
      req.childProfile,
    );
    res
      .status(200)
      .json(formatSuccessResponse(result, "Channel profile retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function initiateUpload(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const session = await creatorService.initiateUpload(req.user!.id, req.body);
    res
      .status(200)
      .json(formatSuccessResponse(session, "Upload session initiated"));
  } catch (error) {
    next(error);
  }
}

export async function completeUpload(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await creatorService.completeUpload(
      req.user!.id,
      req.body.videoId,
    );
    res.status(200).json(formatSuccessResponse(result, result.message));
  } catch (error) {
    next(error);
  }
}

export async function createDraft(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const video = await creatorService.createVideoDraft(req.user!.id, req.body);
    res
      .status(201)
      .json(formatSuccessResponse(video, "Video draft created successfully"));
  } catch (error) {
    next(error);
  }
}

export async function getVideos(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const query = {
      status: req.query.status as any,
      page: (req.query.page as any) || 1,
      limit: (req.query.limit as any) || 20,
    };
    const result = await creatorService.getVideos(req.user!.id, query);
    res
      .status(200)
      .json(
        formatSuccessResponse(
          result.data,
          "Creator videos retrieved",
          result.meta,
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function getVideo(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const video = await creatorService.getVideoById(req.user!.id, req.params.id);
    res
      .status(200)
      .json(formatSuccessResponse(video, "Video details retrieved"));
  } catch (error) {
    next(error);
  }
}

export async function updateVideo(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const updated = await creatorService.updateVideo(
      req.user!.id,
      req.params.id,
      req.body,
    );
    res
      .status(200)
      .json(formatSuccessResponse(updated, "Video updated successfully"));
  } catch (error) {
    next(error);
  }
}

export async function submitForReview(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const submitted = await creatorService.submitForReview(
      req.user!.id,
      req.params.id,
    );
    res
      .status(200)
      .json(
        formatSuccessResponse(
          submitted,
          "Video submitted to moderation queue for review",
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function deleteVideo(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await creatorService.deleteVideo(req.user!.id, req.params.id);
    res.status(200).json(formatSuccessResponse(null, result.message));
  } catch (error) {
    next(error);
  }
}

export async function initiateThumbnailUpload(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const contentType = (req.body && req.body.contentType) || "image/jpeg";
    const result = await creatorService.initiateThumbnailUpload(
      req.user!.id,
      contentType,
    );
    res
      .status(200)
      .json(formatSuccessResponse(result, "Thumbnail upload initiated"));
  } catch (error) {
    next(error);
  }
}
