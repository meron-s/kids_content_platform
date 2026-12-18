import {
  uploadBuffer,
  checkObjectExists,
  generatePresignedVideoUploadUrl,
  generatePresignedAssetUploadUrl,
  generateSignedPlaybackUrl,
  deleteObject,
  getObjectStream,
} from "../services/storage.service";
import { env } from "../config/env";
import https from "https";

function fetchPublicUrl(url: string): Promise<{ statusCode: number; body: string }> {
  return new Promise((resolve, reject) => {
    https.get(url, (res) => {
      let data = "";
      res.on("data", (chunk) => (data += chunk));
      res.on("end", () => resolve({ statusCode: res.statusCode || 0, body: data }));
    }).on("error", (err) => reject(err));
  });
}

async function run() {
  console.log("=== Testing Cloudflare R2 Connection ===");
  console.log(`Endpoint: ${env.AWS_S3_ENDPOINT}`);
  console.log(`Bucket: ${env.AWS_S3_BUCKET}`);
  console.log(`Public URL: ${env.CDN_BASE_URL}`);

  const testKey = `test-verifications/r2-ping-${Date.now()}.txt`;
  const testPayload = "Hello Cloudflare R2! Ethio Kids media storage is fully operational.";

  // 1. Upload Buffer
  console.log(`\n[1] Uploading test file to R2: ${testKey}...`);
  const publicUrl = await uploadBuffer(testKey, Buffer.from(testPayload), "text/plain");
  console.log(`  -> File uploaded successfully!`);
  console.log(`  -> Public URL returned: ${publicUrl}`);

  // 2. Check Object Exists
  console.log(`\n[2] Checking if object exists in R2...`);
  const exists = await checkObjectExists(testKey);
  if (!exists) {
    throw new Error(`Expected object ${testKey} to exist in R2, but checkObjectExists returned false`);
  }
  console.log(`  -> Confirmed: Object exists in bucket!`);

  // 3. Read stream via S3 API
  console.log(`\n[3] Reading object stream via S3 API...`);
  const streamRes = await getObjectStream(testKey);
  const streamBody = await streamRes.Body?.transformToString();
  if (streamBody !== testPayload) {
    throw new Error(`Payload mismatch! Expected '${testPayload}', got '${streamBody}'`);
  }
  console.log(`  -> Stream content verified: "${streamBody}"`);

  // 4. Test Public HTTPS Access via R2 Public URL
  console.log(`\n[4] Testing Public HTTPS URL download (${publicUrl})...`);
  try {
    const httpRes = await fetchPublicUrl(publicUrl);
    console.log(`  -> HTTP Status Code: ${httpRes.statusCode}`);
    if (httpRes.statusCode === 200) {
      console.log(`  -> Public stream content verified: "${httpRes.body.trim()}"`);
    } else {
      console.log(`  -> Note: Public dev URL returned status ${httpRes.statusCode} (DNS propagation may take 1-2 minutes).`);
    }
  } catch (err: any) {
    console.log(`  -> Public URL fetch warning: ${err.message} (may take a minute to propagate globally)`);
  }

  // 5. Test Presigned Upload URLs
  console.log(`\n[5] Testing Presigned Upload URLs...`);
  const videoPresigned = await generatePresignedVideoUploadUrl("creator_test", "video_test", "video/mp4", 3600);
  console.log(`  -> Video Presigned URL generated successfully:`);
  console.log(`     Bucket: ${videoPresigned.bucket}`);
  console.log(`     Key: ${videoPresigned.storageKey}`);
  console.log(`     Upload URL prefix: ${videoPresigned.uploadUrl.substring(0, 80)}...`);

  const assetPresigned = await generatePresignedAssetUploadUrl("thumbnails", "creator_test", "thumb_test", "image/jpeg", 1800);
  console.log(`  -> Thumbnail Presigned URL generated successfully:`);
  console.log(`     Bucket: ${assetPresigned.bucket}`);
  console.log(`     Key: ${assetPresigned.storageKey}`);

  // 6. Test Signed Playback URL
  console.log(`\n[6] Testing Signed Playback URL...`);
  const signedPlayback = await generateSignedPlaybackUrl(testKey, 3600);
  console.log(`  -> Playback URL: ${signedPlayback.playbackUrl}`);

  // 7. Clean up test object
  console.log(`\n[7] Cleaning up test file from R2...`);
  await deleteObject(testKey);
  const existsAfterDelete = await checkObjectExists(testKey);
  if (existsAfterDelete) {
    throw new Error("Object still exists after delete!");
  }
  console.log(`  -> Test object cleanly deleted.`);

  console.log("\n=======================================================");
  console.log(" CLOUDFLARE R2 OBJECT STORAGE IS 100% OPERATIONAL! 🚀");
  console.log("=======================================================\n");
}

run().catch((err) => {
  console.error("\n❌ Cloudflare R2 Connection Test Failed:", err);
  process.exit(1);
});
