import express, { Express } from "express";
import cors from "cors";
import helmet from "helmet";
import { env } from "./config/env";
import { requestLogger } from "./middlewares/request-logger.middleware";
import { notFoundHandler } from "./middlewares/not-found.middleware";
import { errorHandler } from "./middlewares/error.middleware";
import { apiV1Router } from "./routes";
import * as storageService from "./services/storage.service";

export function createApp(): Express {
  const app = express();

  app.use(
    helmet({
      crossOriginResourcePolicy: { policy: "cross-origin" },
    }),
  );
  app.use(
    cors({
      origin: env.CORS_ORIGIN === "*" ? "*" : env.CORS_ORIGIN.split(","),
      credentials: true,
    }),
  );
  app.use(
    express.json({
      limit: "25mb",
      verify: (req: any, _res, buf) => {
        req.rawBody = buf;
      },
    }),
  );
  app.use(express.urlencoded({ limit: "25mb", extended: true }));
  app.use(requestLogger);

  app.use("/api/v1", apiV1Router);

  // Root welcome & health route
  app.get("/", (_req, res) => {
    res.status(200).json({
      name: "Ethio Kids Backend API",
      status: "online",
      version: "1.0.0",
      healthCheck: "/api/v1/health",
    });
  });

  // Direct S3 proxy route for MinIO bucket assets
  app.get("/ethio-kids-media/*", async (req, res, next) => {
    try {
      const storageKey = req.path.replace(/^\/ethio-kids-media\//, "");
      const range = req.headers.range;
      const s3Res = await storageService.getObjectStream(storageKey, range);

      if (s3Res.ContentRange) {
        res.status(206);
        res.setHeader("Content-Range", s3Res.ContentRange);
      } else {
        res.status(200);
      }

      res.setHeader("Content-Type", s3Res.ContentType || "video/mp4");
      res.setHeader("Accept-Ranges", "bytes");
      if (s3Res.ContentLength) {
        res.setHeader("Content-Length", s3Res.ContentLength);
      }

      if (s3Res.Body) {
        return (s3Res.Body as any).pipe(res);
      }
      next();
    } catch {
      next();
    }
  });

  app.use(notFoundHandler);
  app.use(errorHandler);

  return app;
}

export const app = createApp();
