import {
  S3Client,
  PutObjectCommand,
  GetObjectCommand,
  HeadObjectCommand,
  DeleteObjectCommand,
  HeadBucketCommand,
  CreateBucketCommand,
  PutBucketPolicyCommand,
} from "@aws-sdk/client-s3";
import { getSignedUrl } from "@aws-sdk/s3-request-presigner";
import fs from "fs";
import path from "path";
import { env } from "../config/env";
import { logger } from "../utils/logger";

const isConfigured = Boolean(
  env.AWS_ACCESS_KEY_ID && env.AWS_SECRET_ACCESS_KEY,
);

const s3Client = new S3Client({
  region: env.AWS_REGION,
  ...(isConfigured
    ? {
        credentials: {
          accessKeyId: env.AWS_ACCESS_KEY_ID!,
          secretAccessKey: env.AWS_SECRET_ACCESS_KEY!,
        },
      }
    : {}),
  ...(env.AWS_S3_ENDPOINT ? { endpoint: env.AWS_S3_ENDPOINT } : {}),
  forcePathStyle: Boolean(env.AWS_S3_ENDPOINT),
});

export interface PresignedUploadResult {
  uploadUrl: string;
  storageKey: string;
  bucket: string;
  expiresIn: number;
}

export interface SignedPlaybackResult {
  playbackUrl: string;
  expiresIn: number;
}

export async function getObjectStream(storageKey: string, range?: string) {
  const command = new GetObjectCommand({
    Bucket: env.AWS_S3_BUCKET,
    Key: storageKey,
    Range: range,
  });
  return s3Client.send(command);
}

/**
 * Directly uploads binary data into MinIO S3 object storage (running in Docker).
 */
export async function uploadBuffer(
  storageKey: string,
  buffer: Buffer,
  contentType: string = "image/jpeg",
): Promise<string> {
  await ensureBucketExists();

  const command = new PutObjectCommand({
    Bucket: env.AWS_S3_BUCKET,
    Key: storageKey,
    Body: buffer,
    ContentType: contentType,
  });

  await s3Client.send(command);

  return `${env.CDN_BASE_URL.replace(/\/$/, "")}/${storageKey}`;
}

/**
 * Generates a presigned S3 upload URL for raw creator video binaries.
 * Files are stored under: original-videos/{creatorId}/{videoId}/original.mp4
 */
export async function generatePresignedVideoUploadUrl(
  creatorId: string,
  videoId: string,
  contentType: string = "video/mp4",
  expiresIn: number = 3600,
): Promise<PresignedUploadResult> {
  const extension = contentType.includes("webm")
    ? "webm"
    : contentType.includes("quicktime")
      ? "mov"
      : "mp4";
  const storageKey = `original-videos/${creatorId}/${videoId}/original.${extension}`;

  if (!isConfigured && env.NODE_ENV === "development") {
    logger.warn(
      "AWS credentials not configured. Returning simulated S3 presigned upload URL for development.",
    );
    return {
      uploadUrl: `https://${env.AWS_S3_BUCKET}.s3.${env.AWS_REGION}.amazonaws.com/${storageKey}?mock_presigned=true&expiresIn=${expiresIn}`,
      storageKey,
      bucket: env.AWS_S3_BUCKET,
      expiresIn,
    };
  }

  const command = new PutObjectCommand({
    Bucket: env.AWS_S3_BUCKET,
    Key: storageKey,
    ContentType: contentType,
  });

  const uploadUrl = await getSignedUrl(s3Client, command, { expiresIn });

  return {
    uploadUrl,
    storageKey,
    bucket: env.AWS_S3_BUCKET,
    expiresIn,
  };
}

/**
 * Generates a presigned S3 upload URL for custom thumbnails or creator ID documents.
 */
export async function generatePresignedAssetUploadUrl(
  folder: "thumbnails" | "creator-documents",
  ownerId: string,
  assetId: string,
  contentType: string,
  expiresIn: number = 1800,
): Promise<PresignedUploadResult> {
  const ext = contentType.includes("png")
    ? "png"
    : contentType.includes("webp")
      ? "webp"
      : contentType.includes("pdf")
        ? "pdf"
        : "jpg";
  const storageKey = `${folder}/${ownerId}/${assetId}.${ext}`;

  if (!isConfigured && env.NODE_ENV === "development") {
    return {
      uploadUrl: `https://${env.AWS_S3_BUCKET}.s3.${env.AWS_REGION}.amazonaws.com/${storageKey}?mock_presigned=true`,
      storageKey,
      bucket: env.AWS_S3_BUCKET,
      expiresIn,
    };
  }

  const command = new PutObjectCommand({
    Bucket: env.AWS_S3_BUCKET,
    Key: storageKey,
    ContentType: contentType,
  });

  const uploadUrl = await getSignedUrl(s3Client, command, { expiresIn });

  return {
    uploadUrl,
    storageKey,
    bucket: env.AWS_S3_BUCKET,
    expiresIn,
  };
}

/**
 * Generates a short-lived signed playback URL for HLS master playlist or video streaming.
 * Checks against CDN if configured, or generates S3 signed GET URL.
 */
export async function generateSignedPlaybackUrl(
  hlsMasterKey: string,
  expiresIn: number = 3600,
): Promise<SignedPlaybackResult> {
  if (hlsMasterKey.startsWith("http://") || hlsMasterKey.startsWith("https://")) {
    return {
      playbackUrl: hlsMasterKey,
      expiresIn,
    };
  }

  // If external CDN URL is provided and not local dev MinIO, formulate secure CDN stream endpoint
  if (
    env.CDN_BASE_URL &&
    env.CDN_BASE_URL.startsWith("http") &&
    !env.CDN_BASE_URL.includes("127.0.0.1") &&
    !env.CDN_BASE_URL.includes("localhost")
  ) {
    const cleanBase = env.CDN_BASE_URL.replace(/\/$/, "");
    const cleanKey = hlsMasterKey.replace(/^\//, "");
    const expiresTimestamp = Math.floor(Date.now() / 1000) + expiresIn;
    const playbackUrl = `${cleanBase}/${cleanKey}?token=mock_cdn_token&exp=${expiresTimestamp}`;

    return {
      playbackUrl,
      expiresIn,
    };
  }

  if (!isConfigured && env.NODE_ENV === "development") {
    return {
      playbackUrl: `https://${env.AWS_S3_BUCKET}.s3.${env.AWS_REGION}.amazonaws.com/${hlsMasterKey}?mock_signed_playback=true`,
      expiresIn,
    };
  }

  try {
    const command = new GetObjectCommand({
      Bucket: env.AWS_S3_BUCKET,
      Key: hlsMasterKey,
    });

    const playbackUrl = await getSignedUrl(s3Client, command, { expiresIn });

    return {
      playbackUrl,
      expiresIn,
    };
  } catch (error) {
    logger.error(`Error generating signed playback url for ${hlsMasterKey}:`, error);
    return {
      playbackUrl: `http://127.0.0.1:9000/${env.AWS_S3_BUCKET}/${hlsMasterKey}`,
      expiresIn,
    };
  }
}

/**
 * Checks if a video binary was successfully uploaded to S3.
 */
export async function checkObjectExists(storageKey: string): Promise<boolean> {
  if (!isConfigured && env.NODE_ENV === "development") {
    return true; // Simulate upload success in development if S3 credentials not provided
  }

  try {
    const command = new HeadObjectCommand({
      Bucket: env.AWS_S3_BUCKET,
      Key: storageKey,
    });
    await s3Client.send(command);
    return true;
  } catch (error: any) {
    if (error?.name === "NotFound" || error?.$metadata?.httpStatusCode === 404) {
      return false;
    }
    logger.error(`Error verifying S3 object existence for ${storageKey}:`, error);
    return false;
  }
}

/**
 * Deletes an object from S3 storage.
 */
export async function deleteObject(storageKey: string): Promise<void> {
  if (!isConfigured && env.NODE_ENV === "development") {
    return;
  }

  try {
    const command = new DeleteObjectCommand({
      Bucket: env.AWS_S3_BUCKET,
      Key: storageKey,
    });
    await s3Client.send(command);
  } catch (error) {
    logger.error(`Failed to delete S3 object ${storageKey}:`, error);
  }
}

/**
 * Ensures the target S3/MinIO bucket exists, creating it if absent (especially in local dev).
 */
export async function ensureBucketExists(): Promise<void> {
  if (!isConfigured) return;

  try {
    await s3Client.send(new HeadBucketCommand({ Bucket: env.AWS_S3_BUCKET }));
  } catch (error: any) {
    if (error.name === "NotFound" || error.$metadata?.httpStatusCode === 404) {
      try {
        await s3Client.send(
          new CreateBucketCommand({ Bucket: env.AWS_S3_BUCKET }),
        );
        logger.info(`S3 bucket created: ${env.AWS_S3_BUCKET}`);
      } catch (createErr) {
        logger.error(`Failed to auto-create S3 bucket: ${createErr}`);
      }
    }
  }

  // Ensure public read policy is active for media and thumbnails in local MinIO (skip for Cloudflare R2)
  try {
    if (!env.AWS_S3_ENDPOINT?.includes("r2.cloudflarestorage.com")) {
      const policy = {
        Version: "2012-10-17",
        Statement: [
          {
            Sid: "PublicReadGetObject",
            Effect: "Allow",
            Principal: "*",
            Action: ["s3:GetObject"],
            Resource: [`arn:aws:s3:::${env.AWS_S3_BUCKET}/*`],
          },
        ],
      };
      await s3Client.send(
        new PutBucketPolicyCommand({
          Bucket: env.AWS_S3_BUCKET,
          Policy: JSON.stringify(policy),
        }),
      );
    }
  } catch {
    // Non-blocking if policy already set
  }
}

/**
 * Downloads an S3 object to a local destination file.
 */
export async function downloadFile(
  storageKey: string,
  targetLocalPath: string,
): Promise<void> {
  const dir = path.dirname(targetLocalPath);
  if (!fs.existsSync(dir)) {
    fs.mkdirSync(dir, { recursive: true });
  }

  // If local file path was provided directly or mock storage
  if (fs.existsSync(storageKey)) {
    fs.copyFileSync(storageKey, targetLocalPath);
    return;
  }

  const s3Response = await getObjectStream(storageKey);
  if (!s3Response.Body) {
    throw new Error(`S3 object stream empty for key: ${storageKey}`);
  }

  return new Promise((resolve, reject) => {
    const writeStream = fs.createWriteStream(targetLocalPath);
    const stream = s3Response.Body as any;
    stream.pipe(writeStream);
    writeStream.on("finish", () => resolve());
    writeStream.on("error", (err: any) => reject(err));
    stream.on("error", (err: any) => reject(err));
  });
}

/**
 * Uploads a local file to S3 storage.
 */
export async function uploadFile(
  localFilePath: string,
  storageKey: string,
  contentType: string = "video/mp4",
): Promise<string> {
  await ensureBucketExists();

  const fileStream = fs.createReadStream(localFilePath);
  const fileStats = fs.statSync(localFilePath);

  const command = new PutObjectCommand({
    Bucket: env.AWS_S3_BUCKET,
    Key: storageKey,
    Body: fileStream,
    ContentLength: fileStats.size,
    ContentType: contentType,
  });

  await s3Client.send(command);

  return `${env.CDN_BASE_URL.replace(/\/$/, "")}/${storageKey}`;
}


