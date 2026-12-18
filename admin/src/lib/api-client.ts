const BASE_URL =
  process.env.NEXT_PUBLIC_API_URL || "https://ethio-kids.vercel.app/api/v1";

export interface ApiResponse<T = unknown> {
  success: boolean;
  message: string;
  data: T;
  meta?: {
    total?: number;
    page?: number;
    limit?: number;
    totalPages?: number;
  } | null;
}

export class ApiError extends Error {
  status: number;
  data?: unknown;

  constructor(message: string, status: number, data?: unknown) {
    super(message);
    this.name = "ApiError";
    this.status = status;
    this.data = data;
  }
}

const SESSION_MAX_AGE_MS = 8 * 60 * 60 * 1000; // 8 hours
const SESSION_IDLE_TIMEOUT_MS = 2 * 60 * 60 * 1000; // 2 hours inactivity
const SESSION_LOGIN_AT_KEY = "admin_login_at";
const SESSION_LAST_ACTIVE_KEY = "admin_last_active_at";

function parseJwtExpiryMs(token: string): number | null {
  try {
    const parts = token.split(".");
    if (parts.length !== 3) return null;
    const base64 = parts[1].replace(/-/g, "+").replace(/_/g, "/");
    const padded = base64.padEnd(base64.length + ((4 - (base64.length % 4)) % 4), "=");
    const payload = JSON.parse(atob(padded));
    return typeof payload?.exp === "number" ? payload.exp * 1000 : null;
  } catch {
    return null;
  }
}

export function clearAdminSession(): void {
  if (typeof window === "undefined") return;
  localStorage.removeItem("admin_token");
  localStorage.removeItem("admin_user");
  localStorage.removeItem(SESSION_LOGIN_AT_KEY);
  localStorage.removeItem(SESSION_LAST_ACTIVE_KEY);
  document.cookie = "admin_token=; path=/; max-age=0; SameSite=Lax";
}

export function touchAdminActivity(): void {
  if (typeof window === "undefined") return;
  if (localStorage.getItem("admin_token")) {
    localStorage.setItem(SESSION_LAST_ACTIVE_KEY, String(Date.now()));
  }
}

export function isAdminSessionExpired(): boolean {
  if (typeof window === "undefined") return true;
  const token = localStorage.getItem("admin_token");
  if (!token) return true;

  const now = Date.now();
  const jwtExpMs = parseJwtExpiryMs(token);
  if (jwtExpMs !== null && now >= jwtExpMs) {
    return true;
  }

  const loginAt = Number(localStorage.getItem(SESSION_LOGIN_AT_KEY) || "0");
  const lastActiveAt = Number(localStorage.getItem(SESSION_LAST_ACTIVE_KEY) || "0");

  // Require timestamps created on login; sessions without timestamps (legacy 7d tokens) expire immediately
  if (!loginAt || !lastActiveAt) {
    return true;
  }
  if (now - loginAt >= SESSION_MAX_AGE_MS) {
    return true;
  }
  if (now - lastActiveAt >= SESSION_IDLE_TIMEOUT_MS) {
    return true;
  }
  return false;
}

function getStoredToken(): string | null {
  if (typeof window === "undefined") return null;
  if (isAdminSessionExpired()) {
    clearAdminSession();
    return null;
  }
  return (
    localStorage.getItem("admin_token") ||
    document.cookie
      .split("; ")
      .find((row) => row.startsWith("admin_token="))
      ?.split("=")[1] ||
    null
  );
}

export function setStoredToken(token: string | null) {
  if (typeof window === "undefined") return;
  if (token) {
    const now = String(Date.now());
    localStorage.setItem("admin_token", token);
    localStorage.setItem(SESSION_LOGIN_AT_KEY, now);
    localStorage.setItem(SESSION_LAST_ACTIVE_KEY, now);
    document.cookie = `admin_token=${token}; path=/; max-age=${Math.floor(SESSION_MAX_AGE_MS / 1000)}; SameSite=Lax`;
  } else {
    clearAdminSession();
  }
}

async function request<T>(
  endpoint: string,
  options: RequestInit = {},
): Promise<ApiResponse<T>> {
  const url = `${BASE_URL}${endpoint.startsWith("/") ? endpoint : `/${endpoint}`}`;
  const token = getStoredToken();

  const headers: Record<string, string> = {
    "Content-Type": "application/json",
    Accept: "application/json",
    ...(options.headers as Record<string, string>),
  };

  if (token) {
    headers["Authorization"] = `Bearer ${token}`;
  }

  const response = await fetch(url, {
    ...options,
    headers,
  });

  const json = await response.json().catch(() => null);

  if (!response.ok) {
    if (response.status === 401 && !endpoint.includes("/auth/login")) {
      setStoredToken(null);
      if (typeof window !== "undefined") {
        window.dispatchEvent(new Event("admin:unauthorized"));
        if (!window.location.pathname.startsWith("/login")) {
          window.location.href = "/login";
        }
      }
    }

    const errorMsg =
      json?.message || `Request failed with status ${response.status}`;
    throw new ApiError(errorMsg, response.status, json);
  }

  return json as ApiResponse<T>;
}

export const apiClient = {
  get: <T>(endpoint: string, options?: RequestInit) =>
    request<T>(endpoint, { ...options, method: "GET" }),

  post: <T>(endpoint: string, body?: unknown, options?: RequestInit) =>
    request<T>(endpoint, {
      ...options,
      method: "POST",
      body: body ? JSON.stringify(body) : undefined,
    }),

  put: <T>(endpoint: string, body?: unknown, options?: RequestInit) =>
    request<T>(endpoint, {
      ...options,
      method: "PUT",
      body: body ? JSON.stringify(body) : undefined,
    }),

  patch: <T>(endpoint: string, body?: unknown, options?: RequestInit) =>
    request<T>(endpoint, {
      ...options,
      method: "PATCH",
      body: body ? JSON.stringify(body) : undefined,
    }),

  delete: <T>(endpoint: string, options?: RequestInit) =>
    request<T>(endpoint, { ...options, method: "DELETE" }),
};
