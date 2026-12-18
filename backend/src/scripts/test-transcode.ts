import path from "path";
import fs from "fs";
import {
  probeVideo,
  extractThumbnails,
  transcodeToHls,
} from "../services/transcode.service";

async function verifyEndToEndPipeline() {
  console.log("==================================================");
  console.log("🎬 Ethio Kids - Video Transcoding Pipeline E2E Test");
  console.log("==================================================");

  const sampleVideoPath = path.resolve(
    __dirname,
    "../../../assets/video_2026-11-18_17-32-36.mp4",
  );

  console.log(`[1/4] Checking sample video file: ${sampleVideoPath}`);
  if (!fs.existsSync(sampleVideoPath)) {
    throw new Error(`Sample video file not found at: ${sampleVideoPath}`);
  }
  const fileStat = fs.statSync(sampleVideoPath);
  console.log(`      File size: ${(fileStat.size / (1024 * 1024)).toFixed(2)} MB`);

  // Step 1: Probe
  console.log(`[2/4] Running ffprobe inspection...`);
  const probe = await probeVideo(sampleVideoPath);
  console.log(`      Resolution: ${probe.width}x${probe.height} (${probe.isVertical ? "Vertical/Short" : "Horizontal/Long"})`);
  console.log(`      Duration: ${probe.durationSec} seconds`);
  console.log(`      Bitrate: ${(probe.bitrate / 1000).toFixed(0)} kbps`);
  console.log(`      Codec: ${probe.codec}`);

  if (probe.width <= 0 || probe.height <= 0 || probe.durationSec <= 0) {
    throw new Error("Invalid video probe result");
  }

  // Step 2: Thumbnails
  const outputDir = path.resolve(__dirname, "../../tmp-pipeline-verification");
  if (fs.existsSync(outputDir)) {
    fs.rmSync(outputDir, { recursive: true, force: true });
  }
  fs.mkdirSync(outputDir, { recursive: true });

  const thumbsDir = path.join(outputDir, "thumbnails");
  console.log(`[3/4] Extracting thumbnail frames at 0%, 25%, 50% timestamps...`);
  const thumbs = await extractThumbnails(sampleVideoPath, thumbsDir, probe.durationSec);
  console.log(`      Generated ${thumbs.length} thumbnail(s):`);
  for (const t of thumbs) {
    const s = fs.statSync(t);
    console.log(`      - ${path.basename(t)} (${(s.size / 1024).toFixed(1)} KB)`);
  }
  if (thumbs.length === 0) {
    throw new Error("Failed to extract thumbnails");
  }

  // Step 3: HLS Transcoding
  const hlsDir = path.join(outputDir, "hls");
  console.log(`[4/4] Transcoding into adaptive HLS ladder (capped at ${probe.height}p)...`);
  const startTime = Date.now();
  const hlsResult = await transcodeToHls(sampleVideoPath, hlsDir, probe);
  const elapsedSec = ((Date.now() - startTime) / 1000).toFixed(1);

  console.log(`      Completed HLS transcoding in ${elapsedSec}s!`);
  console.log(`      Master Playlist: ${path.basename(hlsResult.masterPlaylistPath)}`);
  const masterContent = fs.readFileSync(hlsResult.masterPlaylistPath, "utf8");
  console.log("--- Master Playlist Content ---");
  console.log(masterContent.trim());
  console.log("-------------------------------");

  for (const r of hlsResult.renditions) {
    console.log(`      Rendition: ${r.name} (${r.resolution}, ${r.bandwidth} bps)`);
    console.log(`      - Playlist: ${path.basename(r.playlistPath)}`);
    console.log(`      - Segments generated: ${r.segmentPaths.length} .ts chunks`);
    if (r.segmentPaths.length === 0) {
      throw new Error(`Rendition ${r.name} produced 0 segment files!`);
    }
  }

  console.log("==================================================");
  console.log("✅ All Transcoding Pipeline verification checks PASSED!");
  console.log("==================================================");

  // Clean up verification directory
  fs.rmSync(outputDir, { recursive: true, force: true });
}

verifyEndToEndPipeline().catch((err) => {
  console.error("❌ Verification failed:", err);
  process.exit(1);
});
