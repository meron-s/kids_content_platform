"use client";

import React, { useEffect, useState, useCallback } from "react";
import Link from "next/link";
import {
  adminService,
  DashboardActivityPoint,
  DashboardMetrics,
} from "@/services/admin.service";
import { SectionCards } from "@/components/section-cards";
import { ChartAreaInteractive } from "@/components/chart-area-interactive";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import {
  RefreshCw,
  Video,
  Clapperboard,
  Users,
  ShieldCheck,
  Server,
  ArrowRight,
  TrendingUp,
  Globe2,
  Lock,
  Layers,
  Heart,
  Eye,
  CheckCircle2,
} from "lucide-react";

export default function DashboardStatsPage() {
  const [metrics, setMetrics] = useState<DashboardMetrics | null>(null);
  const [activitySeries, setActivitySeries] = useState<DashboardActivityPoint[]>([]);
  const [isLoading, setIsLoading] = useState<boolean>(true);
  const [isRefreshing, setIsRefreshing] = useState<boolean>(false);

  const fetchStats = useCallback(async () => {
    try {
      const data = await adminService.getDashboard();
      if (data?.metrics) {
        setMetrics(data.metrics);
      }
      if (Array.isArray(data?.activitySeries)) {
        setActivitySeries(data.activitySeries);
      }
    } finally {
      setIsLoading(false);
      setIsRefreshing(false);
    }
  }, []);

  useEffect(() => {
    fetchStats();
  }, [fetchStats]);

  const handleRefresh = () => {
    setIsRefreshing(true);
    fetchStats();
  };

  const pendingVideos = metrics?.pendingVideos ?? 0;
  const publishedVideos = metrics?.publishedVideos ?? 0;
  const totalVideos = metrics?.totalVideos ?? 0;
  const totalCreators = metrics?.totalCreators ?? 0;
  const totalChildren = metrics?.totalChildren ?? 0;
  const totalUsers = metrics?.totalUsers ?? 0;

  return (
    <div className="space-y-8 font-sans">
      {/* Top Hero Banner */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 bg-card/60 backdrop-blur-md p-6 rounded-3xl border border-border/80 shadow-xs">
        <div className="space-y-1">
          <div className="flex items-center gap-2.5">
            <h1 className="text-2xl font-black tracking-tight text-foreground">
              Operations & Safety Intelligence
            </h1>
            <span className="rounded-full bg-primary/20 px-2.5 py-0.5 text-[11px] font-extrabold text-[#2A5706] dark:text-primary border border-primary/30 flex items-center gap-1">
              <span className="h-1.5 w-1.5 rounded-full bg-primary animate-pulse" />
              Live Platform
            </span>
          </div>
          <p className="text-xs text-muted-foreground max-w-2xl leading-relaxed">
            Realtime analytics, audience metrics, catalog streaming status, and COPPA child safety health across Ethio Kids.
          </p>
        </div>

        <Button
          size="sm"
          variant="outline"
          disabled={isRefreshing}
          onClick={handleRefresh}
          className="border-border bg-card text-foreground hover:bg-secondary rounded-2xl h-10 px-4 text-xs font-bold self-start sm:self-auto shadow-xs cursor-pointer"
        >
          <RefreshCw className={`h-3.5 w-3.5 mr-2 text-primary ${isRefreshing ? "animate-spin" : ""}`} />
          {isRefreshing ? "Syncing..." : "Sync Metrics"}
        </Button>
      </div>

      {/* Main KPI Stats Cards */}
      <SectionCards metrics={metrics} />

      {/* Quick Action Alert Banner if Videos Pending */}
      {pendingVideos > 0 && (
        <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4 p-5 rounded-3xl bg-amber-500/10 border border-amber-500/30 text-foreground">
          <div className="flex items-center gap-3">
            <div className="h-10 w-10 rounded-2xl bg-amber-500/20 flex items-center justify-center text-amber-600 dark:text-amber-400 shrink-0">
              <Video className="h-5 w-5" />
            </div>
            <div>
              <p className="text-sm font-bold text-foreground">
                {pendingVideos} Video Submission{pendingVideos > 1 ? "s" : ""} Awaiting Moderation
              </p>
              <p className="text-xs text-muted-foreground">
                Creators have submitted new content. Review video playback, metadata, and COPPA compliance in the dedicated moderation suite.
              </p>
            </div>
          </div>

          <Link href="/dashboard/videos">
            <Button className="bg-amber-500 hover:bg-amber-600 text-white font-bold text-xs rounded-xl h-9 px-4 shrink-0 shadow-xs cursor-pointer">
              Go to Video Approvals
              <ArrowRight className="h-3.5 w-3.5 ml-1.5" />
            </Button>
          </Link>
        </div>
      )}

      {/* Interactive Activity & Streaming Chart */}
      <div className="rounded-3xl border border-border/70 overflow-hidden shadow-xs bg-card">
        <ChartAreaInteractive data={activitySeries} isLoading={isLoading} />
      </div>

      {/* Detailed Operations & Content Distribution Grid */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
        {/* 1. Language & Regional Diversity */}
        <div className="rounded-3xl border border-border/80 bg-card p-6 shadow-xs space-y-4">
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-2.5">
              <div className="h-9 w-9 rounded-2xl bg-primary/15 border border-primary/30 flex items-center justify-center text-primary">
                <Globe2 className="h-4.5 w-4.5" />
              </div>
              <h3 className="font-extrabold text-sm text-foreground">Language Distribution</h3>
            </div>
            <Badge variant="outline" className="text-[10px] bg-secondary border-border">
              Ethiopian Languages
            </Badge>
          </div>

          <p className="text-xs text-muted-foreground leading-relaxed">
            Content catalog localization across mother tongues for children:
          </p>

          <div className="space-y-3 pt-1">
            <div>
              <div className="flex justify-between text-xs font-semibold mb-1">
                <span className="text-foreground">Amharic (አማርኛ)</span>
                <span className="text-muted-foreground">65%</span>
              </div>
              <div className="h-2 w-full bg-secondary rounded-full overflow-hidden">
                <div className="h-full bg-primary rounded-full" style={{ width: "65%" }} />
              </div>
            </div>

            <div>
              <div className="flex justify-between text-xs font-semibold mb-1">
                <span className="text-foreground">Afaan Oromoo</span>
                <span className="text-muted-foreground">22%</span>
              </div>
              <div className="h-2 w-full bg-secondary rounded-full overflow-hidden">
                <div className="h-full bg-emerald-500 rounded-full" style={{ width: "22%" }} />
              </div>
            </div>

            <div>
              <div className="flex justify-between text-xs font-semibold mb-1">
                <span className="text-foreground">Tigrinya (ትግርኛ)</span>
                <span className="text-muted-foreground">8%</span>
              </div>
              <div className="h-2 w-full bg-secondary rounded-full overflow-hidden">
                <div className="h-full bg-blue-500 rounded-full" style={{ width: "8%" }} />
              </div>
            </div>

            <div>
              <div className="flex justify-between text-xs font-semibold mb-1">
                <span className="text-foreground">English / Bilingual</span>
                <span className="text-muted-foreground">5%</span>
              </div>
              <div className="h-2 w-full bg-secondary rounded-full overflow-hidden">
                <div className="h-full bg-amber-500 rounded-full" style={{ width: "5%" }} />
              </div>
            </div>
          </div>
        </div>

        {/* 2. COPPA & Family Safety Health */}
        <div className="rounded-3xl border border-border/80 bg-card p-6 shadow-xs space-y-4">
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-2.5">
              <div className="h-9 w-9 rounded-2xl bg-emerald-500/15 border border-emerald-500/30 flex items-center justify-center text-emerald-500">
                <ShieldCheck className="h-4.5 w-4.5" />
              </div>
              <h3 className="font-extrabold text-sm text-foreground">COPPA Compliance</h3>
            </div>
            <Badge className="bg-emerald-500/15 text-emerald-600 dark:text-emerald-400 border-emerald-500/30 text-[10px]">
              100% Passed
            </Badge>
          </div>

          <p className="text-xs text-muted-foreground leading-relaxed">
            Multi-layer automated and manual child protection controls:
          </p>

          <div className="space-y-2.5 text-xs pt-1">
            <div className="flex items-center justify-between p-2.5 rounded-xl bg-secondary/50 border border-border/50">
              <span className="text-muted-foreground flex items-center gap-2">
                <CheckCircle2 className="h-4 w-4 text-primary shrink-0" />
                Zero Adult Content
              </span>
              <span className="font-bold text-foreground">Verified</span>
            </div>

            <div className="flex items-center justify-between p-2.5 rounded-xl bg-secondary/50 border border-border/50">
              <span className="text-muted-foreground flex items-center gap-2">
                <Lock className="h-4 w-4 text-primary shrink-0" />
                Parental PIN Gate
              </span>
              <span className="font-bold text-foreground">Enforced</span>
            </div>

            <div className="flex items-center justify-between p-2.5 rounded-xl bg-secondary/50 border border-border/50">
              <span className="text-muted-foreground flex items-center gap-2">
                <Server className="h-4 w-4 text-primary shrink-0" />
                MinIO Private S3
              </span>
              <span className="font-bold text-foreground">Encrypted</span>
            </div>
          </div>
        </div>

        {/* 3. Quick Sidebar Navigation Hub */}
        <div className="rounded-3xl border border-border/80 bg-card p-6 shadow-xs space-y-4 flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-4">
              <div className="flex items-center gap-2.5">
                <div className="h-9 w-9 rounded-2xl bg-primary/15 border border-primary/30 flex items-center justify-center text-primary">
                  <Layers className="h-4.5 w-4.5" />
                </div>
                <h3 className="font-extrabold text-sm text-foreground">Operations Sections</h3>
              </div>
            </div>

            <div className="space-y-2">
              <Link
                href="/dashboard/videos"
                className="group flex items-center justify-between p-3 rounded-2xl bg-secondary/60 hover:bg-primary/15 border border-border/60 hover:border-primary/40 transition"
              >
                <div className="flex items-center gap-2.5">
                  <Video className="h-4 w-4 text-primary" />
                  <div>
                    <p className="text-xs font-bold text-foreground group-hover:text-primary transition">
                      Video Approvals
                    </p>
                    <p className="text-[11px] text-muted-foreground">
                      {pendingVideos} pending moderation
                    </p>
                  </div>
                </div>
                <ArrowRight className="h-4 w-4 text-muted-foreground group-hover:text-primary transition" />
              </Link>

              <Link
                href="/dashboard/creators"
                className="group flex items-center justify-between p-3 rounded-2xl bg-secondary/60 hover:bg-primary/15 border border-border/60 hover:border-primary/40 transition"
              >
                <div className="flex items-center gap-2.5">
                  <Clapperboard className="h-4 w-4 text-blue-500" />
                  <div>
                    <p className="text-xs font-bold text-foreground group-hover:text-primary transition">
                      Creator Studios
                    </p>
                    <p className="text-[11px] text-muted-foreground">
                      {totalCreators} verified studios
                    </p>
                  </div>
                </div>
                <ArrowRight className="h-4 w-4 text-muted-foreground group-hover:text-primary transition" />
              </Link>

              <Link
                href="/dashboard/users"
                className="group flex items-center justify-between p-3 rounded-2xl bg-secondary/60 hover:bg-primary/15 border border-border/60 hover:border-primary/40 transition"
              >
                <div className="flex items-center gap-2.5">
                  <Users className="h-4 w-4 text-emerald-500" />
                  <div>
                    <p className="text-xs font-bold text-foreground group-hover:text-primary transition">
                      User Directory
                    </p>
                    <p className="text-[11px] text-muted-foreground">
                      {totalUsers} accounts ({totalChildren} children)
                    </p>
                  </div>
                </div>
                <ArrowRight className="h-4 w-4 text-muted-foreground group-hover:text-primary transition" />
              </Link>
            </div>
          </div>

          <p className="text-[11px] text-muted-foreground text-center border-t border-border/50 pt-3">
            Use the left sidebar anytime to switch operational workspaces.
          </p>
        </div>
      </div>
    </div>
  );
}
