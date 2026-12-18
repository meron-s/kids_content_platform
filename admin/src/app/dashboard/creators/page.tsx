"use client";

import React, { useEffect, useState, useCallback } from "react";
import { adminService, AdminCreatorListItem } from "@/services/admin.service";
import { CreatorManagementTable } from "@/components/creator-management-table";
import { Button } from "@/components/ui/button";
import { RefreshCw, Clapperboard, Building, UserCheck } from "lucide-react";

export default function CreatorStudiosPage() {
  const [creators, setCreators] = useState<AdminCreatorListItem[]>([]);
  const [isLoading, setIsLoading] = useState<boolean>(true);
  const [isRefreshing, setIsRefreshing] = useState<boolean>(false);

  const fetchCreators = useCallback(async () => {
    try {
      const res = await adminService.getCreators({ limit: 100 });
      setCreators(res.creators);
    } finally {
      setIsLoading(false);
      setIsRefreshing(false);
    }
  }, []);

  useEffect(() => {
    fetchCreators();
  }, [fetchCreators]);

  const handleRefresh = () => {
    setIsRefreshing(true);
    fetchCreators();
  };

  const pendingCount = creators.filter((c) => c.status === "PENDING_REVIEW").length;

  return (
    <div className="space-y-6">
      {/* Page Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 bg-card/60 backdrop-blur-md p-6 rounded-3xl border border-border/80 shadow-xs">
        <div className="space-y-1">
          <div className="flex items-center gap-2.5">
            <div className="h-9 w-9 rounded-2xl bg-blue-500/15 flex items-center justify-center text-blue-500">
              <Clapperboard className="h-5 w-5" />
            </div>
            <h1 className="text-2xl font-black tracking-tight text-foreground">
              Creator Studios & Channel Verification
            </h1>
            {pendingCount > 0 && (
              <span className="rounded-full bg-blue-500/15 px-2.5 py-0.5 text-xs font-extrabold text-blue-600 dark:text-blue-400 border border-blue-500/30">
                {pendingCount} pending verification
              </span>
            )}
          </div>
          <p className="text-xs text-muted-foreground max-w-2xl leading-relaxed">
            Verify content creator studio applications, review payout preferences, and authorize creators to upload animated movies and series.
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
          {isRefreshing ? "Refreshing..." : "Refresh Creators"}
        </Button>
      </div>

      {/* Creator Management Table */}
      <CreatorManagementTable
        initialCreators={creators}
        onRefresh={fetchCreators}
      />
    </div>
  );
}
