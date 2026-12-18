import { spawn } from "child_process";
import fs from "fs";
import path from "path";
import { logger } from "../utils/logger";

export interface VideoProbeResult {
  width: number;
  height: number;
  durationSec: number;
  bitrate: number;
  codec: string;
  isVertical: boolean;
}

export interface RenditionConfig {
  name: string;
  width: number;
  height: number;
  videoBitrate: string;
  audioBitrate: string;
  bandwidth: number;
}

export interface RenditionResult {
  name: string;
  resolution: string;
  bandwidth: number;
  playlistPath: string;
  segmentPaths: string[];
}

export interface HlsTranscodeResult {
  masterPlaylistPath: string;
  renditions: RenditionResult[];
}

// Check ffmpeg and ffprobe binary paths with system fallbacks
function getFfmpegPath(): string {
  if (process.env.FFMPEG_PATH && fs.existsSync(process.env.FFMPEG_PATH)) {
    return process.env.FFMPEG_PATH;
  }
  if (fs.existsSync("/opt/homebrew/bin/ffmpeg")) {
    return "/opt/homebrew/bin/ffmpeg";
  }
  if (fs.existsSync("/usr/local/bin/ffmpeg")) {
    return "/usr/local/bin/ffmpeg";
  }
  if (fs.existsSync("/usr/bin/ffmpeg")) {
    return "/usr/bin/ffmpeg";
  }
  return "ffmpeg";
}

function getFfprobePath(): string {
  if (process.env.FFPROBE_PATH && fs.existsSync(process.env.FFPROBE_PATH)) {
    return process.env.FFPROBE_PATH;
  }
  if (fs.existsSync("/opt/homebrew/bin/ffprobe")) {
    return "/opt/homebrew/bin/ffprobe";
  }
  if (fs.existsSync("/usr/local/bin/ffprobe")) {
    return "/usr/local/bin/ffprobe";
  }
  if (fs.existsSync("/usr/bin/ffprobe")) {
    return "/usr/bin/ffprobe";
  }
  return "ffprobe";
}

/**
 * Probes technical video metadata using ffprobe.
 */
export async function probeVideo(inputPath: string): Promise<VideoProbeResult> {
  if (!fs.existsSync(inputPath)) {
    throw new Error(`Video file not found at: ${inputPath}`);
  }

  const ffprobeBin = getFfprobePath();

  return new Promise((resolve, reject) => {
    const args = [
      "-v",
      "quiet",
      "-print_format",
      "json",
      "-show_format",
      "-show_streams",
      inputPath,
    ];

    const proc = spawn(ffprobeBin, args);
    let stdout = "";
    let stderr = "";

    proc.stdout.on("data", (data) => {
      stdout += data.toString();
    });

    proc.stderr.on("data", (data) => {
      stderr += data.toString();
    });

    proc.on("close", (code) => {
      if (code !== 0) {
        return reject(
          new Error(`ffprobe failed with exit code ${code}: ${stderr}`),
        );
      }

      try {
        const metadata = JSON.parse(stdout);
        const videoStream = metadata.streams?.find(
          (s: any) => s.codec_type === "video",
        );

        if (!videoStream) {
          return reject(new Error("No valid video stream found in file"));
        }

        const width = parseInt(videoStream.width || "0", 10);
        const height = parseInt(videoStream.height || "0", 10);
        const durationSec = Math.max(
          1,
          Math.round(
            parseFloat(videoStream.duration || metadata.format?.duration || "0"),
          ),
        );
        const bitrate = parseInt(
          videoStream.bit_rate || metadata.format?.bit_rate || "1500000",
          10,
        );
        const codec = videoStream.codec_name || "h264";
        const isVertical = height > width;

        resolve({
          width,
          height,
          durationSec,
          bitrate,
          codec,
          isVertical,
        });
      } catch (err: any) {
        reject(
          new Error(`Failed to parse ffprobe JSON output: ${err.message}`),
        );
      }
    });

    proc.on("error", (err) => {
      reject(new Error(`Failed to spawn ffprobe (${ffprobeBin}): ${err.message}`));
    });
  });
}

/**
 * Extracts 3 preview thumbnail frames at 0%, 25%, and 50% video timestamps.
 */
export async function extractThumbnails(
  inputPath: string,
  outputDir: string,
  durationSec: number,
): Promise<string[]> {
  fs.mkdirSync(outputDir, { recursive: true });
  const ffmpegBin = getFfmpegPath();

  const timestamps = [
    { label: "0", time: Math.min(1, Math.max(0, durationSec * 0.05)) },
    { label: "25", time: Math.max(0.5, durationSec * 0.25) },
    { label: "50", time: Math.max(1, durationSec * 0.5) },
  ];

  const generatedThumbnails: string[] = [];

  for (const item of timestamps) {
    const outputPath = path.join(outputDir, `thumb_${item.label}.jpg`);

    await new Promise<void>((resolve, reject) => {
      const args = [
        "-y",
        "-ss",
        item.time.toFixed(2),
        "-i",
        inputPath,
        "-vframes",
        "1",
        "-q:v",
        "2",
        "-vf",
        "scale='min(1280,iw)':-2",
        outputPath,
      ];

      const proc = spawn(ffmpegBin, args);
      let stderr = "";

      proc.stderr.on("data", (data) => {
        stderr += data.toString();
      });

      proc.on("close", (code) => {
        if (code === 0 && fs.existsSync(outputPath)) {
          generatedThumbnails.push(outputPath);
          resolve();
        } else {
          logger.warn(
            `Thumbnail extraction warning at ${item.time}s: exit code ${code}, stderr: ${stderr}`,
          );
          // If frame extraction at offset fails, try 0s as fallback
          resolve();
        }
      });

      proc.on("error", (err) => {
        logger.warn(`Failed to spawn ffmpeg for thumbnail: ${err.message}`);
        resolve();
      });
    });
  }

  return generatedThumbnails;
}

/**
 * Standard Multi-Bitrate HLS ladder specifications.
 */
function getTargetLadder(probe: VideoProbeResult): RenditionConfig[] {
  const isVertical = probe.isVertical;

  const baseLandscapeLadder: RenditionConfig[] = [
    {
      name: "360p",
      width: 640,
      height: 360,
      videoBitrate: "800k",
      audioBitrate: "96k",
      bandwidth: 896000,
    },
    {
      name: "480p",
      width: 854,
      height: 480,
      videoBitrate: "1400k",
      audioBitrate: "128k",
      bandwidth: 1528000,
    },
    {
      name: "720p",
      width: 1280,
      height: 720,
      videoBitrate: "2800k",
      audioBitrate: "128k",
      bandwidth: 2928000,
    },
    {
      name: "1080p",
      width: 1920,
      height: 1080,
      videoBitrate: "5000k",
      audioBitrate: "192k",
      bandwidth: 5192000,
    },
  ];

  const baseVerticalLadder: RenditionConfig[] = [
    {
      name: "360p",
      width: 360,
      height: 640,
      videoBitrate: "800k",
      audioBitrate: "96k",
      bandwidth: 896000,
    },
    {
      name: "480p",
      width: 480,
      height: 854,
      videoBitrate: "1400k",
      audioBitrate: "128k",
      bandwidth: 1528000,
    },
    {
      name: "720p",
      width: 720,
      height: 1280,
      videoBitrate: "2800k",
      audioBitrate: "128k",
      bandwidth: 2928000,
    },
    {
      name: "1080p",
      width: 1080,
      height: 1920,
      videoBitrate: "5000k",
      audioBitrate: "192k",
      bandwidth: 5192000,
    },
  ];

  const candidateLadder = isVertical ? baseVerticalLadder : baseLandscapeLadder;
  const sourceMajor = isVertical ? probe.height : probe.height;

  // Filter ladder to never upscale beyond source video height
  const activeRenditions = candidateLadder.filter(
    (cfg) => cfg.height <= sourceMajor,
  );

  // If source video resolution is very low, always keep at least the lowest tier
  if (activeRenditions.length === 0) {
    activeRenditions.push(candidateLadder[0]);
  }

  return activeRenditions;
}

/**
 * Transcodes video into adaptive bitrate HLS renditions and writes master.m3u8.
 */
export async function transcodeToHls(
  inputPath: string,
  outputDir: string,
  probe: VideoProbeResult,
): Promise<HlsTranscodeResult> {
  fs.mkdirSync(outputDir, { recursive: true });
  const ffmpegBin = getFfmpegPath();
  const ladder = getTargetLadder(probe);

  const renditionResults: RenditionResult[] = [];

  for (const rendition of ladder) {
    const renditionDir = path.join(outputDir, rendition.name);
    fs.mkdirSync(renditionDir, { recursive: true });

    const playlistPath = path.join(renditionDir, "playlist.m3u8");
    const segmentPattern = path.join(renditionDir, "segment_%03d.ts");

    // Scale maintaining aspect ratio and ensuring dimensions are divisible by 2
    const scaleFilter = probe.isVertical
      ? `scale=${rendition.width}:-2`
      : `scale=-2:${rendition.height}`;

    const args = [
      "-y",
      "-i",
      inputPath,
      "-vf",
      scaleFilter,
      "-c:v",
      "libx264",
      "-preset",
      "veryfast",
      "-profile:v",
      "main",
      "-crf",
      "22",
      "-maxrate",
      rendition.videoBitrate,
      "-bufsize",
      rendition.videoBitrate,
      "-c:a",
      "aac",
      "-b:a",
      rendition.audioBitrate,
      "-ar",
      "44100",
      "-f",
      "hls",
      "-hls_time",
      "6",
      "-hls_playlist_type",
      "vod",
      "-hls_flags",
      "independent_segments",
      "-hls_segment_filename",
      segmentPattern,
      playlistPath,
    ];

    await new Promise<void>((resolve, reject) => {
      const proc = spawn(ffmpegBin, args);
      let stderr = "";

      proc.stderr.on("data", (data) => {
        stderr += data.toString();
      });

      proc.on("close", (code) => {
        if (code !== 0) {
          return reject(
            new Error(
              `FFmpeg transcoding for rendition ${rendition.name} failed (code ${code}): ${stderr}`,
            ),
          );
        }
        resolve();
      });

      proc.on("error", (err) => {
        reject(
          new Error(
            `Failed to spawn FFmpeg for rendition ${rendition.name}: ${err.message}`,
          ),
        );
      });
    });

    // Collect generated segment files
    const allFiles = fs.readdirSync(renditionDir);
    const segmentFiles = allFiles
      .filter((f) => f.endsWith(".ts"))
      .sort()
      .map((f) => path.join(renditionDir, f));

    renditionResults.push({
      name: rendition.name,
      resolution: `${rendition.width}x${rendition.height}`,
      bandwidth: rendition.bandwidth,
      playlistPath,
      segmentPaths: segmentFiles,
    });
  }

  // Generate Master Playlist (master.m3u8) linking all active renditions
  const masterPlaylistPath = path.join(outputDir, "master.m3u8");
  let masterContent = "#EXTM3U\n#EXT-X-VERSION:3\n";

  for (const r of renditionResults) {
    masterContent += `#EXT-X-STREAM-INF:BANDWIDTH=${r.bandwidth},RESOLUTION=${r.resolution},NAME="${r.name}"\n`;
    masterContent += `${r.name}/playlist.m3u8\n`;
  }

  fs.writeFileSync(masterPlaylistPath, masterContent, "utf8");

  return {
    masterPlaylistPath,
    renditions: renditionResults,
  };
}
