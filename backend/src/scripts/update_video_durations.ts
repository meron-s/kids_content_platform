import { prisma } from "../config/database";
import * as storageService from "../services/storage.service";
import * as transcodeService from "../services/transcode.service";
import fs from "fs";
import os from "os";
import path from "path";

async function main() {
  console.log("=== Updating Video Durations with Actual ffprobe Metadata ===");
  const videos = await prisma.video.findMany();
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "probe-update-"));

  for (const v of videos) {
    if (v.originalStorageKey) {
      try {
        const exists = await storageService.checkObjectExists(v.originalStorageKey);
        if (exists) {
          const localFile = path.join(tmpDir, `${v.id}.mp4`);
          await storageService.downloadFile(v.originalStorageKey, localFile);
          const probe = await transcodeService.probeVideo(localFile);
          if (fs.existsSync(localFile)) {
            fs.unlinkSync(localFile);
          }

          if (probe.durationSec > 0) {
            await prisma.video.update({
              where: { id: v.id },
              data: { durationSec: probe.durationSec },
            });
            console.log(`✔ Video "${v.title}" (${v.id}): Updated durationSec from ${v.durationSec} to ${probe.durationSec} (${Math.floor(probe.durationSec / 60)}:${(probe.durationSec % 60).toString().padStart(2, "0")})`);
          }
        }
      } catch (err: any) {
        console.error(`❌ Failed to probe video ${v.id}: ${err.message}`);
      }
    }
  }

  if (fs.existsSync(tmpDir)) {
    fs.rmdirSync(tmpDir);
  }

  console.log("=== Video Durations Update Complete ===");
  await prisma.$disconnect();
}

main().catch((e) => {
  console.error("Migration failed:", e);
  process.exit(1);
});
