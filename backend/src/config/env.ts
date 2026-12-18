import dotenv from "dotenv";
import { z } from "zod";

dotenv.config();

const envSchema = z.object({
  NODE_ENV: z
    .enum(["development", "production", "test"])
    .default("production"),
  PORT: z
    .union([z.string(), z.number()])
    .default(4000)
    .transform((val) => {
      const p = typeof val === "number" ? val : parseInt(val, 10);
      return isNaN(p) || p <= 0 ? 4000 : p;
    }),
  DATABASE_URL: z
    .string()
    .default("postgresql://postgres:postgres@localhost:5432/ethio_kids_db?schema=public"),
  CORS_ORIGIN: z.string().default("*"),
  JWT_SECRET: z
    .string()
    .min(16, "JWT_SECRET must be at least 16 characters long")
    .default("local-dev-jwt-secret-change-in-production"),
  JWT_EXPIRES_IN: z.string().default("7d"),
  // Cloud Object Storage (Cloudflare R2 or S3 / MinIO; configure via environment variables)
  AWS_REGION: z.string().default("auto"),
  AWS_ACCESS_KEY_ID: z.string().default(""),
  AWS_SECRET_ACCESS_KEY: z.string().default(""),
  AWS_S3_BUCKET: z.string().default("ethio-kids-media"),
  AWS_S3_ENDPOINT: z.string().optional(),
  // CDN & Streaming delivery (configure via environment variables)
  CDN_BASE_URL: z.string().default(""),
  CDN_SIGNING_KEY: z.string().optional(),
  CDN_KEY_PAIR_ID: z.string().optional(),
  // Base platform URL for payment callbacks & webhooks
  APP_BASE_URL: z.string().default("https://ethio-kids.vercel.app"),
  // Links.et Ethiopian receipt verification API (never hardcode live keys)
  LINKS_ET_BASE_URL: z.string().default("https://links.et"),
  LINKS_ET_API_KEY: z.string().optional(),
  // Chapa Payment Gateway (configure via environment variables)
  CHAPA_PUBLIC_KEY: z.string().optional(),
  CHAPA_SECRET_KEY: z.string().optional(),
  CHAPA_ENCRYPTION_KEY: z.string().optional(),
  CHAPA_WEBHOOK_SECRET: z.string().optional(),
  // Stripe Payment Gateway (configure via environment variables)
  STRIPE_SECRET_KEY: z.string().optional(),
  STRIPE_PUBLISHABLE_KEY: z.string().optional(),
  STRIPE_WEBHOOK_SECRET: z.string().optional(),
  // Redis Cache & Queues (BullMQ)
  REDIS_HOST: z.string().default("127.0.0.1"),
  REDIS_PORT: z
    .union([z.string(), z.number()])
    .default(6379)
    .transform((val) => {
      const p = typeof val === "number" ? val : parseInt(val, 10);
      return isNaN(p) || p <= 0 ? 6379 : p;
    }),
  REDIS_PASSWORD: z.string().optional(),
  REDIS_URL: z.string().optional(),
});

const parsedEnv = envSchema.safeParse(process.env);

if (!parsedEnv.success) {
  console.warn("⚠️ Invalid environment variables configuration:", JSON.stringify(parsedEnv.error.format(), null, 2));
}

export const env = parsedEnv.success
  ? parsedEnv.data
  : (envSchema.parse({}) as z.infer<typeof envSchema>);

// Ensure process.env.DATABASE_URL is populated for Prisma CLI and runtime
if (!process.env.DATABASE_URL && env.DATABASE_URL) {
  process.env.DATABASE_URL = env.DATABASE_URL;
}
