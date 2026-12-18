import { Queue, ConnectionOptions } from "bullmq";
import { env } from "./env";
import { logger } from "../utils/logger";

export const redisConnectionOptions: ConnectionOptions = env.REDIS_URL
  ? { url: env.REDIS_URL, maxRetriesPerRequest: null }
  : {
      host: env.REDIS_HOST,
      port: env.REDIS_PORT,
      password: env.REDIS_PASSWORD || undefined,
      maxRetriesPerRequest: null,
      enableReadyCheck: false,
      retryStrategy: (times: number) => {
        if (times > 10) {
          logger.warn(
            `[Redis] Reconnection attempt #${times} exceeded limit. Delaying retry...`,
          );
          return 10000;
        }
        return Math.min(times * 500, 3000);
      },
    };

export interface TranscodeJobData {
  videoId: string;
  storageKey: string;
  creatorId: string;
  jobId: string;
}

export const TRANSCODE_QUEUE_NAME = "video-transcode";

let _transcodeQueue: Queue<TranscodeJobData> | null = null;

export const getTranscodeQueue = (): Queue<TranscodeJobData> | null => {
  if (_transcodeQueue) return _transcodeQueue;
  try {
    _transcodeQueue = new Queue<TranscodeJobData>(TRANSCODE_QUEUE_NAME, {
      connection: redisConnectionOptions,
      defaultJobOptions: {
        attempts: 3,
        backoff: {
          type: "exponential",
          delay: 5000,
        },
        removeOnComplete: 100,
        removeOnFail: 200,
      },
    });

    _transcodeQueue.on("error", (err) => {
      logger.warn(`[BullMQ Queue Error] ${TRANSCODE_QUEUE_NAME}: ${err.message}`);
    });

    return _transcodeQueue;
  } catch (err: any) {
    logger.warn(`[BullMQ Init Warning] Failed to initialize queue: ${err.message}`);
    return null;
  }
};

export const transcodeQueue = new Proxy({} as Queue<TranscodeJobData>, {
  get(_target, prop) {
    const queue = getTranscodeQueue();
    if (!queue) {
      if (prop === "add") {
        return async () => {
          logger.warn("[BullMQ] Redis is not connected; job skipped in serverless mode.");
          return null;
        };
      }
      return undefined;
    }
    const val = (queue as any)[prop];
    return typeof val === "function" ? val.bind(queue) : val;
  },
});
