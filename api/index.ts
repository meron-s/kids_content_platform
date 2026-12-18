import { app } from "../backend/src/app";

export default function handler(req: any, res: any) {
  try {
    return app(req, res);
  } catch (err: any) {
    console.error("Vercel Invocation Error:", err);
    return res.status(500).json({
      error: "Internal Server Error in Serverless Handler",
      message: err?.message || String(err),
    });
  }
}
