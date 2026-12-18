import { Request, Response, NextFunction } from "express";
import * as videoService from "./video.service";
import { formatSuccessResponse } from "../../utils/response";

export async function listVideos(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await videoService.listPublishedVideos(
      {
        categoryId: req.query.categoryId as string,
        ageBand: req.query.ageBand as string,
        videoType: req.query.videoType as string,
        language: req.query.language as string,
        search: req.query.search as string,
        page: req.query.page ? Number(req.query.page) : undefined,
        limit: req.query.limit ? Number(req.query.limit) : undefined,
      },
      req.childProfile,
      req.user?.id,
    );
    res
      .status(200)
      .json(
        formatSuccessResponse(
          result.videos,
          "Published videos retrieved successfully",
          result.pagination,
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function requestPlayback(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const authorization = await videoService.getPlaybackAuthorization(
      req.params.id,
      req.user,
      req.childProfile,
    );
    res
      .status(200)
      .json(
        formatSuccessResponse(
          authorization,
          "Playback authorization granted successfully",
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function streamVideo(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    await videoService.streamVideo(req.params.id, req, res);
  } catch (error) {
    next(error);
  }
}

export async function streamHlsAsset(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const videoId = req.params.id;
    const assetPath = req.params[0] || "master.m3u8";
    await videoService.streamHlsAsset(videoId, assetPath, req, res);
  } catch (error) {
    next(error);
  }
}

export async function getThumbnail(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    await videoService.streamThumbnail(req.params.id, res);
  } catch (error) {
    next(error);
  }
}

export async function listShorts(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await videoService.listShortVideos(
      {
        limit: req.query.limit ? Number(req.query.limit) : undefined,
        cursor: req.query.cursor as string,
        ageBand: req.query.ageBand as string,
        language: req.query.language as string,
      },
      req.childProfile,
      req.user?.id,
    );
    res
      .status(200)
      .json(
        formatSuccessResponse(
          result.shorts,
          "Short videos retrieved successfully",
          { total: result.count },
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function toggleFavorite(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await videoService.toggleFavorite(
      req.params.id,
      req.childProfile,
      req.user?.id,
    );
    res
      .status(200)
      .json(
        formatSuccessResponse(
          result,
          result.isFavorite ? "Video favorited" : "Video unfavorited",
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function removeFavorite(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await videoService.removeFavorite(
      req.params.id,
      req.childProfile,
      req.user?.id,
    );
    res.status(200).json(formatSuccessResponse(result, "Favorite removed"));
  } catch (error) {
    next(error);
  }
}

export async function listFavorites(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await videoService.listFavorites(
      req.childProfile,
      req.user?.id,
    );
    res
      .status(200)
      .json(
        formatSuccessResponse(
          result.videos,
          "Saved favorites retrieved successfully",
          { total: result.count },
        ),
      );
  } catch (error) {
    next(error);
  }
}

export async function updateProgress(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await videoService.updateProgress(
      req.params.id,
      {
        progressSec: req.body.progressSec,
        durationSec: req.body.durationSec,
        completed: req.body.completed,
      },
      req.childProfile,
      req.user?.id,
    );
    res
      .status(200)
      .json(formatSuccessResponse(result, "Watch progress updated"));
  } catch (error) {
    next(error);
  }
}

export async function getProgress(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await videoService.getProgress(
      req.params.id,
      req.childProfile,
      req.user?.id,
    );
    res
      .status(200)
      .json(formatSuccessResponse(result, "Watch progress fetched"));
  } catch (error) {
    next(error);
  }
}

export async function getChildHistory(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const history = await videoService.getChildHistory(req.params.id);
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

export async function reportVideo(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const report = await videoService.reportVideo(
      req.params.id,
      {
        reason: req.body.reason,
        details: req.body.details,
      },
      req.childProfile,
      req.user?.id,
    );
    res
      .status(200)
      .json(formatSuccessResponse(report, "Video report submitted successfully"));
  } catch (error) {
    next(error);
  }
}

export async function searchVideos(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const result = await videoService.searchVideosAndChannels(
      {
        q: (req.query.q as string) || (req.query.search as string) || "",
        limit: req.query.limit ? Number(req.query.limit) : undefined,
      },
      req.childProfile,
      req.user?.id,
    );
    res
      .status(200)
      .json(
        formatSuccessResponse(result, "Search results retrieved successfully"),
      );
  } catch (error) {
    next(error);
  }
}

export async function getVideoDetails(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const video = await videoService.getVideoDetails(
      req.params.id,
      req.childProfile,
      req.user?.id,
    );
    res
      .status(200)
      .json(formatSuccessResponse(video, "Video details retrieved"));
  } catch (error) {
    next(error);
  }
}
