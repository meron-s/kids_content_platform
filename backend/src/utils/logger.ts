type LogLevel = "info" | "warn" | "error" | "debug";

export const logger = {
  info: (message: string, context?: unknown) => log("info", message, context),
  warn: (message: string, context?: unknown) => log("warn", message, context),
  error: (message: string, context?: unknown) => log("error", message, context),
  debug: (message: string, context?: unknown) => log("debug", message, context),
};

function log(level: LogLevel, message: string, context?: unknown) {
  const timestamp = new Date().toISOString();
  const prefix = `[${timestamp}] [${level.toUpperCase()}]`;
  if (context) {
    console[level === "error" ? "error" : level === "warn" ? "warn" : "log"](
      `${prefix} ${message}`,
      context,
    );
  } else {
    console[level === "error" ? "error" : level === "warn" ? "warn" : "log"](
      `${prefix} ${message}`,
    );
  }
}
