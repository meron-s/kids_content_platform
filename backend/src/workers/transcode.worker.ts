import { Worker, Job } from "bullmq";
import fs from "fs";
import path from "path";
import { prisma } from "../config/database";
import { env } from "../config/env";
import { logger } from "../utils/logger";
import {
  TRANSCODE_QUEUE_NAME,
  TranscodeJobData,
  redisConnectionOptions,
} from "../config/queue";
import * as storageService from "../services/storage.service";
import * as transcodeService from "../services/transcode.service";
import { VideoStatus, JobStatus, VideoAssetType } from "@prisma/client";

function mapRenditionAssetType(name: string): VideoAssetType {
  switch (name) {
    case "360p":
      return VideoAssetType.RENDITION_360P;
    case "480p":
      return VideoAssetType.RENDITION_480P;
    case "720p":
      return VideoAssetType.RENDITION_720P;
    case "1080p":
      return VideoAssetType.RENDITION_1080P;
    default:
      return VideoAssetType.RENDITION_360P;
  }
}

export async function processTranscodeJob(job: Job<TranscodeJobData>): Promise<void> {
  const { videoId, storageKey, jobId } = job.data;
  logger.info(`[Transcode Worker] Starting job #${job.id} for video ${videoId}`);

  const workspace = path.join("/tmp", "ethio-kids-transcode", `job_${job.id || Date.now()}`);
  const localSourcePath = path.join(workspace, "source.mp4");
  const thumbsDir = path.join(workspace, "thumbnails");
  const hlsDir = path.join(workspace, "hls");

  try {
    fs.mkdirSync(workspace, { recursive: true });

    // 1. Update Video and Job status to PROCESSING
    if (jobId) {
      await prisma.videoProcessingJob.update({
        where: { id: jobId },
        data: {
          status: JobStatus.PROCESSING,
          startedAt: new Date(),
          attempts: { increment: 1 },
        },
      });
    }

    await prisma.video.update({
      where: { id: videoId },
      data: { status: VideoStatus.PROCESSING },
    });

    // 2. Download original raw video from S3/MinIO
    logger.info(`[Transcode Worker] Downloading raw video from key: ${storageKey}`);
    await storageService.downloadFile(storageKey, localSourcePath);

    // 3. Probe video technical metadata
    logger.info(`[Transcode Worker] Probing video streams with ffprobe`);
    const probe = await transcodeService.probeVideo(localSourcePath);
    logger.info(
      `[Transcode Worker] Probe complete: ${probe.width}x${probe.height}, ${probe.durationSec}s, ${probe.codec}`,
    );

    // 4. Extract 3 thumbnail preview frames
    logger.info(`[Transcode Worker] Extracting thumbnail preview frames`);
    const generatedThumbnails = await transcodeService.extractThumbnails(
      localSourcePath,
      thumbsDir,
      probe.durationSec,
    );

    // 5. Transcode to multi-bitrate HLS with master.m3u8
    logger.info(`[Transcode Worker] Transcoding to multi-bitrate HLS ladder`);
    const hlsResult = await transcodeService.transcodeToHls(
      localSourcePath,
      hlsDir,
      probe,
    );

    // 6. Upload HLS Master Playlist & Segments to S3
    logger.info(`[Transcode Worker] Uploading HLS assets to S3 storage`);
    const masterS3Key = `processed-videos/${videoId}/master.m3u8`;
    await storageService.uploadFile(
      hlsResult.masterPlaylistPath,
      masterS3Key,
      "application/vnd.apple.mpegurl",
    );

    const assetRecords: Array<{
      videoId: string;
      type: VideoAssetType;
      storageKey: string;
      resolution?: string;
      bandwidth?: number;
    }> = [
      {
        videoId,
        type: VideoAssetType.MASTER_PLAYLIST,
        storageKey: masterS3Key,
      },
    ];

    for (const r of hlsResult.renditions) {
      const renditionPlaylistKey = `processed-videos/${videoId}/${r.name}/playlist.m3u8`;
      await storageService.uploadFile(
        r.playlistPath,
        renditionPlaylistKey,
        "application/vnd.apple.mpegurl",
      );

      for (const seg of r.segmentPaths) {
        const segFilename = path.basename(seg);
        const segKey = `processed-videos/${videoId}/${r.name}/${segFilename}`;
        await storageService.uploadFile(seg, segKey, "video/mp2t");
      }

      assetRecords.push({
        videoId,
        type: mapRenditionAssetType(r.name),
        storageKey: renditionPlaylistKey,
        resolution: r.resolution,
        bandwidth: r.bandwidth,
      });
    }

    // 7. Upload generated thumbnails to S3
    const uploadedThumbUrls: string[] = [];
    for (const thumb of generatedThumbnails) {
      const thumbFilename = path.basename(thumb);
      const thumbKey = `thumbnails/${videoId}/${thumbFilename}`;
      const thumbUrl = await storageService.uploadFile(thumb, thumbKey, "image/jpeg");
      uploadedThumbUrls.push(thumbUrl);

      assetRecords.push({
        videoId,
        type: VideoAssetType.THUMBNAIL,
        storageKey: thumbKey,
      });
    }

    // 8. Persist assets & advance video status in database
    logger.info(`[Transcode Worker] Persisting VideoAssets and advancing video state machine`);
    const currentVideo = await prisma.video.findUnique({
      where: { id: videoId },
      select: { thumbnailUrl: true },
    });

    // If no custom thumbnail was added by the creator, pick one randomly from the extracted video frames
    let selectedThumbnailUrl = currentVideo?.thumbnailUrl;
    if (!selectedThumbnailUrl && uploadedThumbUrls.length > 0) {
      const randomIndex = Math.floor(Math.random() * uploadedThumbUrls.length);
      selectedThumbnailUrl = uploadedThumbUrls[randomIndex];
      logger.info(
        `[Transcode Worker] No custom thumbnail provided. Assigned random frame: ${selectedThumbnailUrl}`,
      );
    }

    await prisma.$transaction(async (tx) => {
      // Remove old assets if re-processing
      await tx.videoAsset.deleteMany({ where: { videoId } });

      // Create new video asset records
      await tx.videoAsset.createMany({
        data: assetRecords,
      });

      // Update Video with duration, HLS master key, and set to PENDING_REVIEW (awaits admin moderation)
      await tx.video.update({
        where: { id: videoId },
        data: {
          durationSec: probe.durationSec,
          hlsMasterKey: masterS3Key,
          thumbnailUrl: selectedThumbnailUrl,
          status: VideoStatus.PENDING_REVIEW,
        },
      });

      // Mark Job as COMPLETED
      if (jobId) {
        await tx.videoProcessingJob.update({
          where: { id: jobId },
          data: {
            status: JobStatus.COMPLETED,
            completedAt: new Date(),
          },
        });
      }
    });

    logger.info(
      `[Transcode Worker] ✅ Video ${videoId} successfully transcoded into HLS with ${hlsResult.renditions.length} renditions!`,
    );
  } catch (error: any) {
    logger.error(`[Transcode Worker] ❌ Transcoding failed for video ${videoId}:`, error);

    // Update job and video status on failure
    try {
      if (jobId) {
        await prisma.videoProcessingJob.update({
          where: { id: jobId },
          data: {
            status: JobStatus.FAILED,
            errorDetails: error?.message || "Unknown transcoding error",
          },
        });
      }

      await prisma.video.update({
        where: { id: videoId },
        data: { status: VideoStatus.PROCESSING_FAILED },
      });
    } catch (cleanupDbErr) {
      logger.error(`[Transcode Worker] Failed to update error status in DB:`, cleanupDbErr);
    }

    throw error;
  } finally {
    // 9. Clean up temporary directory
    if (fs.existsSync(workspace)) {
      try {
        fs.rmSync(workspace, { recursive: true, force: true });
        logger.info(`[Transcode Worker] Cleaned up temporary workspace: ${workspace}`);
      } catch (rmErr) {
        logger.warn(`[Transcode Worker] Failed to clean up temp workspace: ${rmErr}`);
      }
    }
  }
}

let workerInstance: Worker<TranscodeJobData> | null = null;

export function startTranscodeWorker(): Worker<TranscodeJobData> {
  if (workerInstance) {
    return workerInstance;
  }

  workerInstance = new Worker<TranscodeJobData>(
    TRANSCODE_QUEUE_NAME,
    async (job) => {
      await processTranscodeJob(job);
    },
    {
      connection: redisConnectionOptions,
      concurrency: 1, // Encode 1 video at a time to prevent CPU overload
    },
  );

  workerInstance.on("completed", (job) => {
    logger.info(`[Transcode Worker] Job #${job.id} for video ${job.data.videoId} completed`);
  });

  workerInstance.on("failed", (job, err) => {
    logger.error(
      `[Transcode Worker] Job #${job?.id} for video ${job?.data.videoId} failed: ${err.message}`,
    );
  });

  workerInstance.on("error", (err) => {
    logger.warn(`[Transcode Worker Error]: ${err.message}`);
  });

  logger.info(`[Transcode Worker] Initialized and listening for video-transcode jobs`);
  return workerInstance;
}

export async function stopTranscodeWorker(): Promise<void> {
  if (workerInstance) {
    await workerInstance.close();
    workerInstance = null;
    logger.info(`[Transcode Worker] Stopped`);
  }
}
