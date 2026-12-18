"use client";

import { Badge } from "@/components/ui/badge";
import { DashboardMetrics } from "@/services/admin.service";
import {
  VideoIcon,
  ShieldAlertIcon,
  ClapperboardIcon,
  UsersIcon,
  CheckCircle2,
  TrendingUp,
} from "lucide-react";

export function SectionCards({
  metrics,
}: {
  metrics?: DashboardMetrics | null;
}) {
  const totalVideos = metrics?.totalVideos ?? 0;
  const pendingVideos = metrics?.pendingVideos ?? 0;
  const publishedVideos = metrics?.publishedVideos ?? 0;
  const totalCreators = metrics?.totalCreators ?? 0;
  const totalChildren = metrics?.totalChildren ?? 0;
  const totalUsers = metrics?.totalUsers ?? 0;

  return (
    <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
      {/* 1. Pending Video Moderation */}
      <div className="relative group overflow-hidden rounded-3xl border border-border/70 bg-card p-5 shadow-xs hover:shadow-lg hover:border-amber-500/40 transition-all duration-300 flex flex-col justify-between">
        <div className="flex items-center justify-between">
          <span className="text-xs font-semibold text-muted-foreground uppercase tracking-wider">
            Pending Moderation
          </span>
          <div className="h-10 w-10 rounded-2xl bg-amber-500/15 border border-amber-500/30 flex items-center justify-center text-amber-500 group-hover:scale-105 transition-transform">
            <ShieldAlertIcon className="h-5 w-5" />
          </div>
        </div>

        <div className="my-3">
          <div className="flex items-baseline gap-2">
            <span className="text-3xl font-black tracking-tight text-foreground">
              {pendingVideos}
            </span>
            <span className="text-xs font-medium text-muted-foreground">
              video{pendingVideos !== 1 ? "s" : ""} in queue
            </span>
          </div>

          <div className="mt-2 flex items-center gap-1.5">
            {pendingVideos > 0 ? (
              <Badge className="bg-amber-500/15 text-amber-600 dark:text-amber-400 border-amber-500/30 text-[10px] font-bold px-2 py-0.5 rounded-lg">
                Action Required
              </Badge>
            ) : (
              <Badge className="bg-primary/20 text-[#2D5A07] dark:text-primary border-primary/30 text-[10px] font-bold px-2 py-0.5 rounded-lg">
                Queue Clear
              </Badge>
            )}
          </div>
        </div>

        <p className="text-[11px] text-muted-foreground border-t border-border/50 pt-2.5">
          Awaiting COPPA child safety checks
        </p>
      </div>

      {/* 2. Published Catalog */}
      <div className="relative group overflow-hidden rounded-3xl border border-border/70 bg-card p-5 shadow-xs hover:shadow-lg hover:border-primary/40 transition-all duration-300 flex flex-col justify-between">
        <div className="flex items-center justify-between">
          <span className="text-xs font-semibold text-muted-foreground uppercase tracking-wider">
            Live Kids Catalog
          </span>
          <div className="h-10 w-10 rounded-2xl bg-primary/15 border border-primary/30 flex items-center justify-center text-primary group-hover:scale-105 transition-transform">
            <VideoIcon className="h-5 w-5" />
          </div>
        </div>

        <div className="my-3">
          <div className="flex items-baseline gap-2">
            <span className="text-3xl font-black tracking-tight text-foreground">
              {publishedVideos}
            </span>
            <span className="text-xs font-medium text-muted-foreground">
              / {totalVideos} uploaded
            </span>
          </div>

          <div className="mt-2 flex items-center gap-1.5">
            <Badge className="bg-primary/20 text-[#2D5A07] dark:text-primary border-primary/40 text-[10px] font-bold px-2 py-0.5 rounded-lg">
              MinIO S3 Stream
            </Badge>
          </div>
        </div>

        <p className="text-[11px] text-muted-foreground border-t border-border/50 pt-2.5">
          Streamable on Android & iOS apps
        </p>
      </div>

      {/* 3. Creator Studios */}
      <div className="relative group overflow-hidden rounded-3xl border border-border/70 bg-card p-5 shadow-xs hover:shadow-lg hover:border-blue-500/40 transition-all duration-300 flex flex-col justify-between">
        <div className="flex items-center justify-between">
          <span className="text-xs font-semibold text-muted-foreground uppercase tracking-wider">
            Content Creators
          </span>
          <div className="h-10 w-10 rounded-2xl bg-blue-500/15 border border-blue-500/30 flex items-center justify-center text-blue-500 group-hover:scale-105 transition-transform">
            <ClapperboardIcon className="h-5 w-5" />
          </div>
        </div>

        <div className="my-3">
          <div className="flex items-baseline gap-2">
            <span className="text-3xl font-black tracking-tight text-foreground">
              {totalCreators}
            </span>
            <span className="text-xs font-medium text-muted-foreground">
              verified studios
            </span>
          </div>

          <div className="mt-2 flex items-center gap-1.5">
            <Badge className="bg-blue-500/15 text-blue-600 dark:text-blue-400 border-blue-500/30 text-[10px] font-bold px-2 py-0.5 rounded-lg">
              Creator Studio
            </Badge>
          </div>
        </div>

        <p className="text-[11px] text-muted-foreground border-t border-border/50 pt-2.5">
          Active animation & educational artists
        </p>
      </div>

      {/* 4. Active Children / Audience */}
      <div className="relative group overflow-hidden rounded-3xl border border-border/70 bg-card p-5 shadow-xs hover:shadow-lg hover:border-emerald-500/40 transition-all duration-300 flex flex-col justify-between">
        <div className="flex items-center justify-between">
          <span className="text-xs font-semibold text-muted-foreground uppercase tracking-wider">
            Kids Audience
          </span>
          <div className="h-10 w-10 rounded-2xl bg-emerald-500/15 border border-emerald-500/30 flex items-center justify-center text-emerald-500 group-hover:scale-105 transition-transform">
            <UsersIcon className="h-5 w-5" />
          </div>
        </div>

        <div className="my-3">
          <div className="flex items-baseline gap-2">
            <span className="text-3xl font-black tracking-tight text-foreground">
              {totalChildren}
            </span>
            <span className="text-xs font-medium text-muted-foreground">
              child profiles
            </span>
          </div>

          <div className="mt-2 flex items-center gap-1.5">
            <Badge className="bg-emerald-500/15 text-emerald-600 dark:text-emerald-400 border-emerald-500/30 text-[10px] font-bold px-2 py-0.5 rounded-lg flex items-center gap-1">
              <TrendingUp className="h-3 w-3" />
              {totalUsers} Registered Users
            </Badge>
          </div>
        </div>

        <p className="text-[11px] text-muted-foreground border-t border-border/50 pt-2.5">
          Protected with PIN and screen-time
        </p>
      </div>
    </div>
  );
}
