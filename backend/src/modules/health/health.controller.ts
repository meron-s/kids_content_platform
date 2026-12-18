import { Request, Response, NextFunction } from "express";
import { checkHealth } from "./health.service";
import { formatSuccessResponse } from "../../utils/response";

export async function check(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  try {
    const health = await checkHealth();
    res.status(200).json(formatSuccessResponse(health, "System health check"));
  } catch (error) {
    next(error);
  }
}
