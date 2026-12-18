import { prisma } from "../../config/database";

export interface HealthCheckResult {
  status: "ok" | "degraded";
  timestamp: string;
  uptime: number;
  database: "connected" | "disconnected";
  environment: string;
}

export async function checkHealth(): Promise<HealthCheckResult> {
  let dbStatus: "connected" | "disconnected" = "disconnected";

  try {
    await prisma.$queryRaw`SELECT 1`;
    dbStatus = "connected";
  } catch {
    dbStatus = "disconnected";
  }

  return {
    status: dbStatus === "connected" ? "ok" : "degraded",
    timestamp: new Date().toISOString(),
    uptime: process.uptime(),
    database: dbStatus,
    environment: process.env.NODE_ENV || "development",
  };
}
