export interface ApiResponse<T = unknown> {
  success: boolean;
  message: string;
  data: T | null;
  meta: Record<string, unknown> | null;
  error?: {
    code: string;
    details?: unknown;
  };
}

export function formatSuccessResponse<T>(
  data: T,
  message: string = "Operation successful",
  meta: Record<string, unknown> | null = null,
): ApiResponse<T> {
  return {
    success: true,
    message,
    data,
    meta,
  };
}

export function formatErrorResponse(
  message: string,
  code: string,
  details?: unknown,
): ApiResponse<null> {
  return {
    success: false,
    message,
    data: null,
    meta: null,
    error: {
      code,
      details: details ?? null,
    },
  };
}
