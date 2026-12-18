"use client";

import React, { createContext, useContext, useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import {
  apiClient,
  isAdminSessionExpired,
  setStoredToken,
  touchAdminActivity,
} from "./api-client";

export interface AdminUser {
  id: string;
  email: string;
  phone: string;
  role: "ADMIN" | "SUPER_ADMIN" | "MODERATOR";
  status: string;
}

interface AuthContextType {
  user: AdminUser | null;
  token: string | null;
  isLoading: boolean;
  login: (email: string, password: string) => Promise<void>;
  logout: () => void;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [user, setUser] = useState<AdminUser | null>(null);
  const [token, setToken] = useState<string | null>(null);
  const [isLoading, setIsLoading] = useState<boolean>(true);
  const router = useRouter();

  useEffect(() => {
    const expireIfInvalid = () => {
      const hasStoredSession = Boolean(
        localStorage.getItem("admin_token") || localStorage.getItem("admin_user"),
      );
      if (!hasStoredSession) return false;

      if (isAdminSessionExpired()) {
        setToken(null);
        setUser(null);
        setStoredToken(null);
        if (!window.location.pathname.startsWith("/login")) {
          router.push("/login");
        }
        return true;
      }
      return false;
    };

    try {
      const storedToken = localStorage.getItem("admin_token");
      const storedUser = localStorage.getItem("admin_user");
      if (storedToken && storedUser && !isAdminSessionExpired()) {
        setToken(storedToken);
        setUser(JSON.parse(storedUser));
        touchAdminActivity();
      } else if (storedToken || storedUser) {
        setStoredToken(null);
        if (!window.location.pathname.startsWith("/login")) {
          router.push("/login");
        }
      }
    } catch {
      setStoredToken(null);
    } finally {
      setIsLoading(false);
    }

    const handleUnauthorized = () => {
      setToken(null);
      setUser(null);
      setStoredToken(null);
      if (!window.location.pathname.startsWith("/login")) {
        router.push("/login");
      }
    };

    let lastTouch = 0;
    const handleActivity = () => {
      if (!localStorage.getItem("admin_token")) return;
      const now = Date.now();
      if (now - lastTouch < 30_000) return;
      lastTouch = now;
      if (!expireIfInvalid()) {
        touchAdminActivity();
      }
    };

    const handleVisibilityOrFocus = () => {
      if (document.visibilityState === "visible") {
        expireIfInvalid();
      }
    };

    const expiryInterval = window.setInterval(expireIfInvalid, 60_000);

    window.addEventListener("admin:unauthorized", handleUnauthorized);
    window.addEventListener("mousedown", handleActivity);
    window.addEventListener("keydown", handleActivity);
    window.addEventListener("touchstart", handleActivity);
    window.addEventListener("focus", handleVisibilityOrFocus);
    document.addEventListener("visibilitychange", handleVisibilityOrFocus);

    return () => {
      window.clearInterval(expiryInterval);
      window.removeEventListener("admin:unauthorized", handleUnauthorized);
      window.removeEventListener("mousedown", handleActivity);
      window.removeEventListener("keydown", handleActivity);
      window.removeEventListener("touchstart", handleActivity);
      window.removeEventListener("focus", handleVisibilityOrFocus);
      document.removeEventListener("visibilitychange", handleVisibilityOrFocus);
    };
  }, [router]);

  const login = async (email: string, password: string) => {
    setIsLoading(true);
    try {
      const res = await apiClient.post<{
        tokens: { accessToken: string; refreshToken: string };
        user: AdminUser;
      }>("/auth/login", { identifier: email, password });

      const allowedRoles = ["ADMIN", "SUPER_ADMIN", "MODERATOR"];
      if (!allowedRoles.includes(res.data.user.role)) {
        throw new Error(
          "Access denied. You must have an Administrator account to log in to this portal.",
        );
      }

      const accessToken = res.data.tokens.accessToken;
      const adminUser = res.data.user;

      setToken(accessToken);
      setUser(adminUser);
      setStoredToken(accessToken);
      localStorage.setItem("admin_user", JSON.stringify(adminUser));

      router.push("/dashboard");
    } finally {
      setIsLoading(false);
    }
  };

  const logout = () => {
    setToken(null);
    setUser(null);
    setStoredToken(null);
    router.push("/login");
  };

  return (
    <AuthContext.Provider value={{ user, token, isLoading, login, logout }}>
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const context = useContext(AuthContext);
  if (!context) {
    throw new Error("useAuth must be used within an AuthProvider");
  }
  return context;
}
