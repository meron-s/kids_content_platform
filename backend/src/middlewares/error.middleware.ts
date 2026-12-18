import { Request, Response, NextFunction, ErrorRequestHandler } from "express";
import { AppError } from "../errors/app-error";
import { ErrorCodes } from "../errors/error-codes";
import { formatErrorResponse } from "../utils/response";
import { logger } from "../utils/logger";
import { env } from "../config/env";

export const errorHandler: ErrorRequestHandler = (
  err: Error,
  req: Request,
  res: Response,
  next: NextFunction,
): void => {
  if (err instanceof AppError) {
    res
      .status(err.statusCode)
      .json(formatErrorResponse(err.message, err.code, err.details));
    return;
  }

  if (
    err instanceof SyntaxError &&
    "status" in err &&
    err.status === 400 &&
    "body" in err
  ) {
    res
      .status(400)
      .json(
        formatErrorResponse(
          "Malformed JSON in request body",
          ErrorCodes.BAD_REQUEST,
        ),
      );
    return;
  }

  if ("code" in err && err.code === "P2002") {
    res
      .status(409)
      .json(
        formatErrorResponse(
          "A record with this unique field already exists",
          ErrorCodes.CONFLICT,
        ),
      );
    return;
  }

  if ("code" in err && err.code === "P2025") {
    res
      .status(404)
      .json(
        formatErrorResponse(
          "Requested record was not found",
          ErrorCodes.NOT_FOUND,
        ),
      );
    return;
  }

  logger.error("Unhandled internal exception:", err);

  const message =
    env.NODE_ENV === "production"
      ? "An internal server error occurred"
      : err.message || "An internal server error occurred";

  const details = env.NODE_ENV === "production" ? null : { stack: err.stack };

  res
    .status(500)
    .json(
      formatErrorResponse(message, ErrorCodes.INTERNAL_SERVER_ERROR, details),
    );
};
