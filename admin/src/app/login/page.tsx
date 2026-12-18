"use client";

import React, { useState } from "react";
import { useAuth } from "@/lib/auth-context";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  Card,
  CardContent,
  CardDescription,
  CardFooter,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Lock, Mail, Loader2, Film, Eye, EyeOff } from "lucide-react";

export default function LoginPage() {
  const { login, isLoading } = useAuth();
  const [email, setEmail] = useState("0911000000");
  const [password, setPassword] = useState("1234");
  const [showPassword, setShowPassword] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    if (!/^\d{4}$/.test(password.trim())) {
      setError("Password must be exactly 4 digits.");
      return;
    }
    try {
      await login(email, password);
    } catch (err: unknown) {
      if (err instanceof Error) {
        setError(err.message);
      } else {
        setError("Failed to sign in. Please verify your admin credentials.");
      }
    }
  };

  const handleFillDemo = () => {
    setEmail("0911000000");
    setPassword("1234");
    setError(null);
  };

  return (
    <div className="flex min-h-screen w-full items-center justify-center bg-background p-4 font-sans text-foreground">
      {/* Background glow decorative effects */}
      <div className="absolute top-1/3 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[600px] h-[350px] bg-primary/15 rounded-full blur-[140px] pointer-events-none" />

      <Card className="relative z-10 w-full max-w-md border border-border/80 bg-card/90 backdrop-blur-2xl shadow-2xl rounded-3xl p-2">
        <CardHeader className="space-y-3 text-center pb-2">
          <div className="mx-auto flex h-16 w-16 items-center justify-center rounded-3xl bg-primary text-primary-foreground shadow-lg glow-primary">
            <Film className="h-8 w-8 stroke-[2.2]" />
          </div>
          <div>
            <CardTitle className="text-2xl font-black tracking-tight text-foreground">
              Ethio Kids Admin
            </CardTitle>
            <CardDescription className="text-muted-foreground text-xs mt-1">
              Child Safety, Video Moderation & Creator Studio Operations
            </CardDescription>
          </div>
        </CardHeader>

        <form onSubmit={handleSubmit}>
          <CardContent className="space-y-4 pt-2">
            {error && (
              <div className="rounded-2xl border border-destructive/30 bg-destructive/10 p-3 text-xs text-destructive font-medium">
                {error}
              </div>
            )}

            <div className="space-y-1.5">
              <Label
                htmlFor="email"
                className="text-xs font-bold text-foreground"
              >
                Admin Phone or Email
              </Label>
              <div className="relative">
                <Mail className="absolute left-3.5 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
                <Input
                  id="email"
                  type="text"
                  required
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  placeholder="0911000000 or admin@ethio-kids.com"
                  className="pl-10 h-11 rounded-2xl border-border bg-background/80 text-foreground text-sm focus-visible:ring-primary/40"
                />
              </div>
            </div>

            <div className="space-y-1.5">
              <div className="flex items-center justify-between">
                <Label
                  htmlFor="password"
                  className="text-xs font-bold text-foreground"
                >
                  Password
                </Label>
              </div>
              <div className="relative">
                <Lock className="absolute left-3.5 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
                <Input
                  id="password"
                  type={showPassword ? "text" : "password"}
                  inputMode="numeric"
                  maxLength={4}
                  required
                  value={password}
                  onChange={(e) =>
                    setPassword(e.target.value.replace(/\D/g, "").slice(0, 4))
                  }
                  placeholder="••••"
                  className="pl-10 pr-10 h-11 rounded-2xl border-border bg-background/80 text-foreground text-sm focus-visible:ring-primary/40"
                />
                <button
                  type="button"
                  onClick={() => setShowPassword((prev) => !prev)}
                  aria-label={showPassword ? "Hide password" : "Show password"}
                  className="absolute right-3.5 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground transition-colors cursor-pointer"
                >
                  {showPassword ? (
                    <EyeOff className="h-4 w-4" />
                  ) : (
                    <Eye className="h-4 w-4" />
                  )}
                </button>
              </div>
            </div>

            <Button
              type="submit"
              disabled={isLoading}
              className="w-full h-11 rounded-2xl bg-primary hover:bg-primary/90 text-primary-foreground font-black text-sm tracking-wide shadow-md glow-primary-sm transition cursor-pointer"
            >
              {isLoading ? (
                <>
                  <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                  Authenticating...
                </>
              ) : (
                "Enter Operations Console"
              )}
            </Button>
          </CardContent>

          <CardFooter className="flex flex-col gap-3 pt-0 border-t border-border/50 p-4">
            <div className="flex items-center justify-between w-full">
              <span className="text-[11px] text-muted-foreground">
                Local Super Admin Demo:
              </span>
              <button
                type="button"
                onClick={handleFillDemo}
                className="text-[11px] text-[#2A5706] dark:text-primary font-bold hover:underline cursor-pointer"
              >
                Autofill Credentials
              </button>
            </div>
            <p className="text-[10px] text-center text-muted-foreground/80">
              Protected by COPPA strict compliance filters and role-based
              access.
            </p>
          </CardFooter>
        </form>
      </Card>
    </div>
  );
}
