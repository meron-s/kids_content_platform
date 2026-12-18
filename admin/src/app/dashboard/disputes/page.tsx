"use client";

import React, { useEffect, useState, useCallback } from "react";
import {
  adminService,
  AdminVideoReportItem,
} from "@/services/admin.service";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { SearchInput } from "@/components/search-input";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import {
  ShieldAlert,
  RefreshCw,
  CheckCircle2,
  XCircle,
  Eye,
  AlertTriangle,
  FileText,
  Video,
  User,
  Clock,
  Loader2,
  Trash2,
} from "lucide-react";
import { toast } from "sonner";

export default function DisputeManagementPage() {
  const [reports, setReports] = useState<AdminVideoReportItem[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [isRefreshing, setIsRefreshing] = useState(false);

  // Filter & Search
  const [statusFilter, setStatusFilter] = useState("ALL");
  const [searchQuery, setSearchQuery] = useState("");

  // Action Dialog State
  const [selectedReport, setSelectedReport] = useState<AdminVideoReportItem | null>(null);
  const [adminNotes, setAdminNotes] = useState("");
  const [isUpdating, setIsUpdating] = useState(false);

  const fetchReports = useCallback(async () => {
    try {
      const res = await adminService.getVideoReports({
        status: statusFilter !== "ALL" ? statusFilter : undefined,
        limit: 100,
      });
      setReports(res.reports);
    } catch (err: any) {
      toast.error(err.message || "Failed to load dispute reports");
    } finally {
      setIsLoading(false);
      setIsRefreshing(false);
    }
  }, [statusFilter]);

  useEffect(() => {
    fetchReports();
  }, [fetchReports]);

  const handleRefresh = () => {
    setIsRefreshing(true);
    fetchReports();
  };

  const handleOpenDetail = (report: AdminVideoReportItem) => {
    setSelectedReport(report);
    setAdminNotes(report.adminNotes || "");
  };

  const handleUpdateStatus = async (status: "RESOLVED" | "DISMISSED" | "REVIEWED") => {
    if (!selectedReport) return;
    setIsUpdating(true);
    try {
      await adminService.resolveVideoReport(selectedReport.id, {
        status,
        adminNotes: adminNotes.trim() || undefined,
      });
      toast.success(`Dispute marked as ${status}`);
      setSelectedReport(null);
      fetchReports();
    } catch (err: any) {
      toast.error(err.message || "Failed to update dispute status");
    } finally {
      setIsUpdating(false);
    }
  };

  const handleSuspendVideo = async (videoId: string, videoTitle: string) => {
    if (!confirm(`Are you sure you want to reject/suspend the video "${videoTitle}"?`)) {
      return;
    }
    setIsUpdating(true);
    try {
      await adminService.rejectVideo(videoId, adminNotes.trim() || "Violated child-safe content policy");
      if (selectedReport) {
        await adminService.resolveVideoReport(selectedReport.id, {
          status: "RESOLVED",
          adminNotes: `Video suspended: ${adminNotes.trim() || "Policy violation"}`,
        });
      }
      toast.success(`Video "${videoTitle}" has been suspended`);
      setSelectedReport(null);
      fetchReports();
    } catch (err: any) {
      toast.error(err.message || "Failed to suspend video");
    } finally {
      setIsUpdating(false);
    }
  };

  const filteredReports = reports.filter((r) => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return true;

    return [
      r.reason,
      r.details,
      r.video?.title,
      r.user?.email,
    ].some((value) =>
      value ? value.toLowerCase().includes(q) : false,
    );
  });

  const pendingCount = reports.filter((r) => r.status === "PENDING").length;
  const resolvedCount = reports.filter((r) => r.status === "RESOLVED").length;
  const dismissedCount = reports.filter((r) => r.status === "DISMISSED").length;

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 bg-card/60 backdrop-blur-md p-6 rounded-3xl border border-border/80 shadow-xs">
        <div className="space-y-1">
          <div className="flex items-center gap-2.5">
            <div className="h-9 w-9 rounded-2xl bg-destructive/15 flex items-center justify-center text-destructive">
              <ShieldAlert className="h-5 w-5" />
            </div>
            <h1 className="text-2xl font-black tracking-tight text-foreground">
              Dispute & Content Moderation
            </h1>
            {pendingCount > 0 && (
              <span className="rounded-full bg-destructive/15 px-2.5 py-0.5 text-xs font-extrabold text-destructive border border-destructive/30">
                {pendingCount} unresolved
              </span>
            )}
          </div>
          <p className="text-xs text-muted-foreground max-w-2xl leading-relaxed">
            Review inappropriate content reports submitted by parents and kids on mobile. Investigate reported videos, attach moderator notes, and take down unsafe content.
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
          {isRefreshing ? "Refreshing..." : "Refresh Reports"}
        </Button>
      </div>

      {/* Metrics Row */}
      <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
        <div className="bg-card p-4 rounded-2xl border border-border/80">
          <p className="text-xs text-muted-foreground font-semibold">Total Reports</p>
          <p className="text-2xl font-black text-foreground mt-1">{reports.length}</p>
        </div>
        <div className="bg-card p-4 rounded-2xl border border-border/80">
          <p className="text-xs text-amber-500 font-semibold">Pending Review</p>
          <p className="text-2xl font-black text-amber-500 mt-1">{pendingCount}</p>
        </div>
        <div className="bg-card p-4 rounded-2xl border border-border/80">
          <p className="text-xs text-emerald-500 font-semibold">Resolved</p>
          <p className="text-2xl font-black text-emerald-500 mt-1">{resolvedCount}</p>
        </div>
        <div className="bg-card p-4 rounded-2xl border border-border/80">
          <p className="text-xs text-muted-foreground font-semibold">Dismissed</p>
          <p className="text-2xl font-black text-foreground mt-1">{dismissedCount}</p>
        </div>
      </div>

      {/* Search & Status Tabs */}
      <div className="flex flex-col sm:flex-row items-stretch sm:items-center justify-between gap-3">
        <div className="relative flex-1 max-w-md">
          <SearchInput
            placeholder="Search report reason, video, reporter..."
            value={searchQuery}
            onValueChange={setSearchQuery}
            containerClassName="flex-1 max-w-md"
            className="pl-10 h-10 rounded-2xl bg-card border-border/80 text-xs"
          />
        </div>

        <div className="flex items-center gap-1.5 p-1 bg-muted/40 rounded-2xl border border-border/70 overflow-x-auto">
          {[
            { id: "ALL", label: "All" },
            { id: "PENDING", label: "Pending" },
            { id: "REVIEWED", label: "Under Review" },
            { id: "RESOLVED", label: "Resolved" },
            { id: "DISMISSED", label: "Dismissed" },
          ].map((tab) => (
            <button
              key={tab.id}
              type="button"
              onClick={() => setStatusFilter(tab.id)}
              className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all whitespace-nowrap ${
                statusFilter === tab.id
                  ? "bg-[#04253A] text-primary dark:bg-primary dark:text-primary-foreground shadow-xs"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              {tab.label}
            </button>
          ))}
        </div>
      </div>

      {/* Reports Table */}
      <div className="rounded-3xl border border-border/70 bg-card overflow-hidden shadow-xs">
        {isLoading ? (
          <div className="flex flex-col items-center justify-center p-16 text-center space-y-3">
            <Loader2 className="h-8 w-8 animate-spin text-primary" />
            <p className="text-xs text-muted-foreground">Loading reports...</p>
          </div>
        ) : filteredReports.length === 0 ? (
          <div className="flex flex-col items-center justify-center p-16 text-center space-y-3">
            <CheckCircle2 className="h-12 w-12 text-emerald-500/80" />
            <h3 className="text-base font-bold text-foreground">No Disputes Found</h3>
            <p className="text-xs text-muted-foreground max-w-sm">
              {statusFilter === "ALL"
                ? "No inappropriate content reports have been submitted."
                : `No reports matching status "${statusFilter}".`}
            </p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left border-collapse text-sm">
              <thead>
                <tr className="border-b border-border/60 bg-muted/30 text-xs font-bold text-muted-foreground uppercase tracking-wider">
                  <th className="py-4 px-5">Reported Video</th>
                  <th className="py-4 px-5">Reporter</th>
                  <th className="py-4 px-5">Reason & Details</th>
                  <th className="py-4 px-5">Status</th>
                  <th className="py-4 px-5">Date</th>
                  <th className="py-4 px-5 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border/50">
                {filteredReports.map((report) => {
                  return (
                    <tr key={report.id} className="hover:bg-muted/30 transition">
                      {/* Video */}
                      <td className="py-4 px-5">
                        <div className="flex items-center gap-3">
                          {report.video?.thumbnailUrl ? (
                            <img
                              src={report.video.thumbnailUrl}
                              alt={report.video.title}
                              className="h-10 w-16 object-cover rounded-lg border border-border/70"
                            />
                          ) : (
                            <div className="h-10 w-16 rounded-lg bg-muted flex items-center justify-center text-muted-foreground">
                              <Video className="h-4 w-4" />
                            </div>
                          )}
                          <div className="max-w-[200px]">
                            <p className="text-xs font-bold text-foreground truncate">
                              {report.video?.title || "Unknown Video"}
                            </p>
                            <p className="text-[11px] text-muted-foreground truncate">
                              By: {report.video?.creator?.displayName || "Studio"}
                            </p>
                          </div>
                        </div>
                      </td>

                      {/* Reporter */}
                      <td className="py-4 px-5 text-xs">
                        <div className="space-y-0.5">
                          <p className="font-semibold text-foreground flex items-center gap-1.5">
                            <User className="h-3.5 w-3.5 text-muted-foreground" />
                            {report.user?.email || "Anonymous Parent"}
                          </p>
                          {report.child && (
                            <p className="text-[11px] text-muted-foreground">
                              Child Profile: {report.child.nickname} ({report.child.ageBand})
                            </p>
                          )}
                        </div>
                      </td>

                      {/* Reason & Details */}
                      <td className="py-4 px-5 text-xs max-w-xs">
                        <p className="font-bold text-destructive flex items-center gap-1">
                          <AlertTriangle className="h-3.5 w-3.5 shrink-0" />
                          {report.reason}
                        </p>
                        {report.details && (
                          <p className="text-muted-foreground text-[11px] truncate mt-0.5">
                            {report.details}
                          </p>
                        )}
                      </td>

                      {/* Status */}
                      <td className="py-4 px-5">
                        {report.status === "PENDING" && (
                          <Badge className="bg-amber-500/15 text-amber-600 dark:text-amber-400 border-amber-500/30 text-xs font-semibold rounded-lg px-2.5 py-0.5">
                            Pending
                          </Badge>
                        )}
                        {report.status === "REVIEWED" && (
                          <Badge className="bg-blue-500/15 text-blue-600 dark:text-blue-400 border-blue-500/30 text-xs font-semibold rounded-lg px-2.5 py-0.5">
                            Under Review
                          </Badge>
                        )}
                        {report.status === "RESOLVED" && (
                          <Badge className="bg-emerald-500/15 text-emerald-600 dark:text-emerald-400 border-emerald-500/30 text-xs font-semibold rounded-lg px-2.5 py-0.5">
                            Resolved
                          </Badge>
                        )}
                        {report.status === "DISMISSED" && (
                          <Badge className="bg-muted text-muted-foreground text-xs font-semibold rounded-lg px-2.5 py-0.5">
                            Dismissed
                          </Badge>
                        )}
                      </td>

                      {/* Date */}
                      <td className="py-4 px-5 text-xs text-muted-foreground">
                        {new Date(report.createdAt).toLocaleDateString("en-US", {
                          month: "short",
                          day: "numeric",
                          year: "numeric",
                        })}
                      </td>

                      {/* Actions */}
                      <td className="py-4 px-5 text-right">
                        <Button
                          size="sm"
                          variant="outline"
                          onClick={() => handleOpenDetail(report)}
                          className="h-8 px-3 rounded-xl text-xs font-bold gap-1.5 cursor-pointer"
                        >
                          <Eye className="h-3.5 w-3.5" />
                          Investigate
                        </Button>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* Investigation & Action Dialog */}
      <Dialog open={Boolean(selectedReport)} onOpenChange={(open) => !open && setSelectedReport(null)}>
        <DialogContent className="sm:max-w-xl rounded-3xl bg-card border-border p-6">
          <DialogHeader>
            <DialogTitle className="text-lg font-black flex items-center gap-2 text-foreground">
              <ShieldAlert className="h-5 w-5 text-destructive" />
              Investigate Content Dispute
            </DialogTitle>
            <DialogDescription className="text-xs text-muted-foreground">
              Review report details, add moderator notes, and resolve or suspend the content.
            </DialogDescription>
          </DialogHeader>

          {selectedReport && (
            <div className="space-y-4 py-2">
              {/* Video Info Card */}
              <div className="flex items-center gap-4 p-3 bg-muted/30 rounded-2xl border border-border/70">
                {selectedReport.video?.thumbnailUrl ? (
                  <img
                    src={selectedReport.video.thumbnailUrl}
                    alt={selectedReport.video.title}
                    className="h-16 w-24 object-cover rounded-xl border border-border/70 shrink-0"
                  />
                ) : (
                  <div className="h-16 w-24 rounded-xl bg-muted flex items-center justify-center text-muted-foreground shrink-0">
                    <Video className="h-6 w-6" />
                  </div>
                )}
                <div className="space-y-1 min-w-0">
                  <h4 className="text-sm font-bold text-foreground truncate">
                    {selectedReport.video?.title || "Video"}
                  </h4>
                  <p className="text-xs text-muted-foreground">
                    Creator: <span className="font-semibold text-foreground">{selectedReport.video?.creator?.displayName || "Studio"}</span>
                  </p>
                  <p className="text-[11px] text-muted-foreground">
                    Current Video Status: <Badge variant="outline" className="text-[10px] ml-1">{selectedReport.video?.status}</Badge>
                  </p>
                </div>
              </div>

              {/* Dispute Details */}
              <div className="space-y-2 p-3 bg-destructive/5 rounded-2xl border border-destructive/20">
                <div className="flex items-center justify-between">
                  <span className="text-xs font-bold text-destructive flex items-center gap-1.5">
                    <AlertTriangle className="h-3.5 w-3.5" />
                    Report Reason: {selectedReport.reason}
                  </span>
                  <span className="text-[11px] text-muted-foreground">
                    {new Date(selectedReport.createdAt).toLocaleString()}
                  </span>
                </div>
                {selectedReport.details && (
                  <p className="text-xs text-foreground/90 bg-card/60 p-2.5 rounded-xl border border-border/60">
                    "{selectedReport.details}"
                  </p>
                )}
                <p className="text-[11px] text-muted-foreground">
                  Reported by: <span className="font-semibold text-foreground">{selectedReport.user?.email || "Parent"}</span>
                  {selectedReport.child && ` • Child Profile: ${selectedReport.child.nickname} (${selectedReport.child.ageBand})`}
                </p>
              </div>

              {/* Moderator Notes */}
              <div className="space-y-1.5">
                <Label htmlFor="adminNotes" className="text-xs font-bold text-foreground">
                  Moderator Resolution Notes:
                </Label>
                <textarea
                  id="adminNotes"
                  rows={3}
                  value={adminNotes}
                  onChange={(e) => setAdminNotes(e.target.value)}
                  placeholder="Enter moderation findings, actions taken, or reason for dismissal..."
                  className="w-full text-xs rounded-xl bg-muted/30 border border-border p-3 focus:outline-none focus:ring-1 focus:ring-primary text-foreground resize-none"
                />
              </div>
            </div>
          )}

          <DialogFooter className="flex flex-col sm:flex-row gap-2 pt-2 border-t border-border/60">
            {selectedReport && selectedReport.video?.status === "PUBLISHED" && (
              <Button
                type="button"
                variant="destructive"
                size="sm"
                disabled={isUpdating}
                onClick={() => handleSuspendVideo(selectedReport.video.id, selectedReport.video.title)}
                className="rounded-xl text-xs font-bold gap-1.5 sm:mr-auto cursor-pointer"
              >
                <Trash2 className="h-3.5 w-3.5" />
                Take Down Video
              </Button>
            )}

            <Button
              type="button"
              variant="outline"
              size="sm"
              disabled={isUpdating}
              onClick={() => handleUpdateStatus("DISMISSED")}
              className="rounded-xl text-xs font-bold border-border cursor-pointer"
            >
              <XCircle className="h-3.5 w-3.5 mr-1 text-muted-foreground" />
              Dismiss Report
            </Button>

            <Button
              type="button"
              size="sm"
              disabled={isUpdating}
              onClick={() => handleUpdateStatus("RESOLVED")}
              className="rounded-xl text-xs font-bold bg-primary text-primary-foreground hover:bg-primary/90 cursor-pointer"
            >
              {isUpdating ? <Loader2 className="h-3.5 w-3.5 animate-spin mr-1" /> : <CheckCircle2 className="h-3.5 w-3.5 mr-1" />}
              Mark as Resolved
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </div>
  );
}
