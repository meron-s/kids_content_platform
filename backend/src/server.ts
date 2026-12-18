import { app } from "./app";
import { env } from "./config/env";
import { connectDatabase, disconnectDatabase } from "./config/database";
import { ensureBucketExists } from "./services/storage.service";
import { startTranscodeWorker, stopTranscodeWorker } from "./workers/transcode.worker";
import { logger } from "./utils/logger";

async function bootstrap() {
  await connectDatabase();
  await ensureBucketExists();

  // Start background media transcoding worker
  try {
    startTranscodeWorker();
  } catch (workerErr) {
    logger.warn(`Failed to initialize transcode worker on boot: ${workerErr}`);
  }

  const server = app.listen(env.PORT, "0.0.0.0", () => {
    logger.info(
      `🚀 Ethio Kids Backend API is running at http://0.0.0.0:${env.PORT} (LAN: http://10.5.2.126:${env.PORT})`,
    );
    logger.info(`📚 Environment: ${env.NODE_ENV}`);
    logger.info(
      `🩺 Health check available at http://localhost:${env.PORT}/api/v1/health`,
    );
  });

  const shutdown = async (signal: string) => {
    logger.info(`Received ${signal}. Gracefully shutting down server...`);
    try {
      await stopTranscodeWorker();
    } catch (workerCloseErr) {
      logger.warn(`Error stopping transcode worker: ${workerCloseErr}`);
    }

    server.close(async () => {
      logger.info("HTTP server closed.");
      await disconnectDatabase();
      process.exit(0);
    });

    setTimeout(() => {
      logger.error("Forced shutdown due to timeout");
      process.exit(1);
    }, 10000);
  };

  process.on("SIGINT", () => shutdown("SIGINT"));
  process.on("SIGTERM", () => shutdown("SIGTERM"));
}

bootstrap().catch((error) => {
  logger.error("Fatal bootstrap error:", error);
  process.exit(1);
});
