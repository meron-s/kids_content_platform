"use client";

import React, { useEffect, useState, useCallback } from "react";
import { adminService, AdminVideoListItem } from "@/services/admin.service";
import { VideoModerationTable } from "@/components/video-moderation-table";
import { Button } from "@/components/ui/button";
import { RefreshCw, Video, Film, ShieldCheck, AlertCircle } from "lucide-react";

export default function VideoApprovalsPage() {
  const [videos, setVideos] = useState<AdminVideoListItem[]>([]);
  const [isLoading, setIsLoading] = useState<boolean>(true);
  const [isRefreshing, setIsRefreshing] = useState<boolean>(false);

  const fetchVideos = useCallback(async () => {
    try {
      const res = await adminService.getVideos({ limit: 100 });
      setVideos(res.videos);
    } finally {
      setIsLoading(false);
      setIsRefreshing(false);
    }
  }, []);

  useEffect(() => {
    fetchVideos();
  }, [fetchVideos]);

  const handleRefresh = () => {
    setIsRefreshing(true);
    fetchVideos();
  };

  const pendingVideosCount = videos.filter((v) => v.status === "PENDING_REVIEW").length;

  return (
    <div className="space-y-6">
      {/* Page Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 bg-card/60 backdrop-blur-md p-6 rounded-3xl border border-border/80 shadow-xs">
        <div className="space-y-1">
          <div className="flex items-center gap-2.5">
            <div className="h-9 w-9 rounded-2xl bg-primary/20 flex items-center justify-center text-primary">
              <Video className="h-5 w-5" />
            </div>
            <h1 className="text-2xl font-black tracking-tight text-foreground">
              Video Approvals & Content Moderation
            </h1>
            {pendingVideosCount > 0 && (
              <span className="rounded-full bg-amber-500/15 px-2.5 py-0.5 text-xs font-extrabold text-amber-600 dark:text-amber-400 border border-amber-500/30">
                {pendingVideosCount} awaiting review
              </span>
            )}
          </div>
          <p className="text-xs text-muted-foreground max-w-2xl leading-relaxed">
            Review video submissions, inspect COPPA child safety criteria, watch the video stream, and publish content to the Ethio Kids mobile app.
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
          {isRefreshing ? "Refreshing..." : "Refresh Queue"}
        </Button>
      </div>

      {/* Video Moderation Table / Cards */}
      <VideoModerationTable
        initialVideos={videos}
        onRefresh={fetchVideos}
      />
    </div>
  );
}
