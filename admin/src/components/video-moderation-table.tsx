"use client";

import React, { useState } from "react";
import Image from "next/image";
import { AdminVideoListItem, adminService } from "@/services/admin.service";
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
import { VideoReviewModal } from "@/components/video-review-modal";
import { toast } from "sonner";
import {
  CheckCircle2,
  XCircle,
  Filter,
  Film,
  Clock,
  Loader2,
  AlertCircle,
  Play,
  LayoutGrid,
  List,
  Eye,
  User,
  Globe2,
  Heart,
  AlertTriangle,
  Pencil,
} from "lucide-react";

interface Props {
  initialVideos: AdminVideoListItem[];
  onRefresh: () => void;
}

const DEFAULT_POSTER = "https://images.unsplash.com/photo-1579783900882-c0d3dad7b119?w=800";
const FALLBACK_SVG = "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='800' height='450' viewBox='0 0 800 450'><rect width='100%' height='100%' fill='%230B1C2A'/><rect x='20' y='20' width='760' height='410' rx='24' fill='%2312293C' stroke='%235ACBFD' stroke-width='3' stroke-opacity='0.4'/><circle cx='400' cy='200' r='54' fill='%235ACBFD'/><polygon points='392,180 418,200 392,220' fill='%2304253A'/><text x='400' y='295' font-family='sans-serif' font-size='24' font-weight='bold' fill='%23FFFFFF' text-anchor='middle'>Ethio Kids Animated Story</text><text x='400' y='325' font-family='sans-serif' font-size='14' fill='%235ACBFD' text-anchor='middle'>Child-Safe Content</text></svg>";

const handleImageError = (e: React.SyntheticEvent<HTMLImageElement, Event>) => {
  const target = e.currentTarget;
  if (target.src !== DEFAULT_POSTER && !target.src.startsWith("data:")) {
    target.src = DEFAULT_POSTER;
  } else if (!target.src.startsWith("data:")) {
    target.src = FALLBACK_SVG;
  }
};

export function VideoModerationTable({ initialVideos, onRefresh }: Props) {
  const [videos, setVideos] = useState<AdminVideoListItem[]>(initialVideos);
  const [selectedStatus, setSelectedStatus] = useState<string>("PENDING_REVIEW");
  const [searchQuery, setSearchQuery] = useState<string>("");
  const [viewMode, setViewMode] = useState<"grid" | "table">("grid");
  const [selectedVideo, setSelectedVideo] = useState<AdminVideoListItem | null>(null);
  const [ageBandFilter, setAgeBandFilter] = useState<string>("ALL");

  // Edit Video State
  const [editingVideo, setEditingVideo] = useState<AdminVideoListItem | null>(null);
  const [editTitle, setEditTitle] = useState("");
  const [editDescription, setEditDescription] = useState("");
  const [editAgeBand, setEditAgeBand] = useState("PRESCHOOL");
  const [editVideoStatus, setEditVideoStatus] = useState("PUBLISHED");
  const [isSavingVideoEdit, setIsSavingVideoEdit] = useState(false);

  const handleOpenEditVideo = (v: AdminVideoListItem, e?: React.MouseEvent) => {
    e?.stopPropagation();
    setEditingVideo(v);
    setEditTitle(v.title);
    setEditDescription(v.description || "");
    setEditAgeBand(v.ageBand);
    setEditVideoStatus(v.status);
  };

  const handleSaveVideoEdit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!editingVideo) return;
    setIsSavingVideoEdit(true);
    try {
      await adminService.updateVideo(editingVideo.id, {
        title: editTitle.trim(),
        description: editDescription.trim() || undefined,
        ageBand: editAgeBand,
        status: editVideoStatus,
      });
      toast.success(`Video "${editTitle}" updated successfully`);
      setEditingVideo(null);
      onRefresh();
    } catch {
      toast.error("Failed to update video details");
    } finally {
      setIsSavingVideoEdit(false);
    }
  };

  React.useEffect(() => {
    setVideos(initialVideos);
  }, [initialVideos]);

  const handleApprove = async (videoToApprove: AdminVideoListItem) => {
    const updated = await adminService.approveVideo(videoToApprove.id);
    setVideos((prev) =>
      prev.map((v) =>
        v.id === videoToApprove.id
          ? { ...v, status: updated.status, publishedAt: updated.publishedAt }
          : v,
      ),
    );
    onRefresh();
  };

  const handleReject = async (videoToReject: AdminVideoListItem, reason: string) => {
    const updated = await adminService.rejectVideo(videoToReject.id, reason);
    setVideos((prev) =>
      prev.map((v) =>
        v.id === videoToReject.id
          ? { ...v, status: updated.status, rejectionReason: reason }
          : v,
      ),
    );
    onRefresh();
  };

  const filteredVideos = videos.filter((v) => {
    const matchesStatus =
      selectedStatus === "ALL" || v.status === selectedStatus;
    const matchesAgeBand =
      ageBandFilter === "ALL" || v.ageBand === ageBandFilter;
    const q = searchQuery.trim().toLowerCase();
    const matchesSearch =
      !q ||
      [
        v.title,
        v.description,
        v.creator?.displayName,
        ...(v.tags ?? []),
      ].some((value) =>
        value ? value.toLowerCase().includes(q) : false,
      );

    return matchesStatus && matchesAgeBand && matchesSearch;
  });

  const pendingCount = videos.filter((v) => v.status === "PENDING_REVIEW").length;
  const publishedCount = videos.filter((v) => v.status === "PUBLISHED").length;
  const rejectedCount = videos.filter((v) => v.status === "REJECTED").length;

  const formatDuration = (seconds?: number | null) => {
    if (!seconds) return "03:45";
    const mins = Math.floor(seconds / 60);
    const secs = seconds % 60;
    return `${mins.toString().padStart(2, "0")}:${secs.toString().padStart(2, "0")}`;
  };

  const formatAgeBand = (band: string) => {
    switch (band) {
      case "TODDLER":
      case "PRESCHOOL":
        return "Toddler (2–4)";
      case "EARLY_CHILDHOOD":
      case "EARLY_ELEMENTARY":
        return "Kids (5–8)";
      case "PRE_TEEN":
      case "LATE_ELEMENTARY":
        return "Pre-Teen (9–12)";
      default:
        return "All Ages";
    }
  };

  return (
    <div className="space-y-6">
      {/* Top Controls Header */}
      <div className="flex flex-col gap-4 bg-card/60 backdrop-blur-md p-4 rounded-3xl border border-border/70 shadow-xs">
        <div className="flex flex-col md:flex-row md:items-center justify-between gap-3">
          {/* Status Navigation Tabs */}
          <div className="flex flex-wrap items-center gap-1.5 p-1 bg-secondary/60 rounded-2xl border border-border/50">
            <button
              type="button"
              onClick={() => setSelectedStatus("PENDING_REVIEW")}
              className={`flex items-center gap-2 px-3.5 py-1.5 rounded-xl text-xs font-bold transition-all ${
                selectedStatus === "PENDING_REVIEW"
                  ? "bg-primary text-primary-foreground shadow-xs glow-primary-sm"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              Pending Moderation
              {pendingCount > 0 && (
                <span className={`text-[10px] px-1.5 py-0.2 rounded-full font-extrabold ${
                  selectedStatus === "PENDING_REVIEW"
                    ? "bg-[#04253A] text-primary"
                    : "bg-amber-500/20 text-amber-600 dark:text-amber-400"
                }`}>
                  {pendingCount}
                </span>
              )}
            </button>

            <button
              type="button"
              onClick={() => setSelectedStatus("ALL")}
              className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all ${
                selectedStatus === "ALL"
                  ? "bg-primary text-primary-foreground shadow-xs"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              All Videos ({videos.length})
            </button>

            <button
              type="button"
              onClick={() => setSelectedStatus("PUBLISHED")}
              className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all ${
                selectedStatus === "PUBLISHED"
                  ? "bg-primary text-primary-foreground shadow-xs"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              Published ({publishedCount})
            </button>

            <button
              type="button"
              onClick={() => setSelectedStatus("REJECTED")}
              className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all ${
                selectedStatus === "REJECTED"
                  ? "bg-primary text-primary-foreground shadow-xs"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              Rejected ({rejectedCount})
            </button>
          </div>

          {/* View Switcher & Actions */}
          <div className="flex items-center gap-2">
            <div className="flex items-center bg-secondary/80 rounded-2xl p-1 border border-border/50">
              <button
                type="button"
                onClick={() => setViewMode("grid")}
                className={`p-1.5 rounded-xl transition ${
                  viewMode === "grid"
                    ? "bg-card text-foreground shadow-xs"
                    : "text-muted-foreground hover:text-foreground"
                }`}
                title="Grid view"
              >
                <LayoutGrid className="h-4 w-4" />
              </button>
              <button
                type="button"
                onClick={() => setViewMode("table")}
                className={`p-1.5 rounded-xl transition ${
                  viewMode === "table"
                    ? "bg-card text-foreground shadow-xs"
                    : "text-muted-foreground hover:text-foreground"
                }`}
                title="Table view"
              >
                <List className="h-4 w-4" />
              </button>
            </div>
          </div>
        </div>

        {/* Search and Filters Bar */}
        <div className="flex flex-col sm:flex-row items-center gap-3">
          <SearchInput
            value={searchQuery}
            onValueChange={setSearchQuery}
            placeholder="Search by video title, creator studio, or tags..."
            containerClassName="flex-1 w-full"
            className="pl-9 bg-background/80 rounded-2xl border-border/70 text-sm focus-visible:ring-primary/40 h-10 w-full"
          />

          <div className="flex items-center gap-2 w-full sm:w-auto">
            <select
              value={ageBandFilter}
              onChange={(e) => setAgeBandFilter(e.target.value)}
              className="h-10 px-3.5 rounded-2xl bg-background/80 border border-border/70 text-xs font-medium text-foreground focus:outline-none focus:ring-2 focus:ring-primary/40 cursor-pointer"
            >
              <option value="ALL">All Age Bands</option>
              <option value="PRESCHOOL">Preschool (2–4)</option>
              <option value="EARLY_ELEMENTARY">Kids (5–8)</option>
              <option value="LATE_ELEMENTARY">Pre-Teen (9–12)</option>
            </select>
          </div>
        </div>
      </div>

      {/* Empty State */}
      {filteredVideos.length === 0 && (
        <div className="text-center py-16 px-4 bg-card/40 rounded-3xl border border-dashed border-border flex flex-col items-center justify-center space-y-3">
          <div className="h-14 w-14 rounded-2xl bg-secondary flex items-center justify-center text-muted-foreground">
            <Film className="h-7 w-7" />
          </div>
          <h3 className="text-base font-bold text-foreground">No videos found</h3>
          <p className="text-xs text-muted-foreground max-w-sm">
            {selectedStatus === "PENDING_REVIEW"
              ? "All creator submissions have been reviewed! Check back when new videos are uploaded."
              : "No videos match your active filter criteria."}
          </p>
          {(searchQuery || ageBandFilter !== "ALL" || selectedStatus !== "ALL") && (
            <Button
              variant="outline"
              size="sm"
              onClick={() => {
                setSearchQuery("");
                setAgeBandFilter("ALL");
                setSelectedStatus("ALL");
              }}
              className="rounded-xl text-xs font-semibold"
            >
              Reset Filters
            </Button>
          )}
        </div>
      )}

      {/* Grid Mode Showcase */}
      {viewMode === "grid" && filteredVideos.length > 0 && (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-5">
          {filteredVideos.map((video) => (
            <div
              key={video.id}
              className="group relative bg-card rounded-3xl border border-border/70 overflow-hidden shadow-xs hover:shadow-xl hover:border-primary/40 transition-all duration-300 flex flex-col"
            >
              {/* Thumbnail Container with Play Trigger */}
              <div
                className="relative aspect-video w-full bg-muted overflow-hidden cursor-pointer"
                onClick={() => setSelectedVideo(video)}
              >
                <img
                  src={video.thumbnailUrl || DEFAULT_POSTER}
                  alt={video.title}
                  onError={handleImageError}
                  className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-500"
                />

                {/* Gradient shade */}
                <div className="absolute inset-0 bg-gradient-to-t from-black/70 via-black/20 to-transparent group-hover:from-black/80 transition-colors" />

                {/* Center Glowing Play Button on Hover */}
                <div className="absolute inset-0 flex items-center justify-center">
                  <div className="h-12 w-12 rounded-full bg-primary text-primary-foreground flex items-center justify-center shadow-lg transform scale-90 group-hover:scale-110 group-hover:shadow-sky-500/50 transition-all duration-300">
                    <Play className="h-5 w-5 fill-current ml-0.5" />
                  </div>
                </div>

                {/* Top Badges */}
                <div className="absolute top-3 left-3 flex items-center gap-1.5">
                  {video.status === "PENDING_REVIEW" && (
                    <Badge className="bg-amber-500/90 backdrop-blur-md text-white font-bold text-[10px] px-2 py-0.5 rounded-lg border-0 shadow-xs">
                      Pending
                    </Badge>
                  )}
                  {video.status === "PUBLISHED" && (
                    <Badge className="bg-emerald-500/90 backdrop-blur-md text-white font-bold text-[10px] px-2 py-0.5 rounded-lg border-0 shadow-xs">
                      Live
                    </Badge>
                  )}
                  {video.status === "REJECTED" && (
                    <Badge className="bg-destructive/90 backdrop-blur-md text-white font-bold text-[10px] px-2 py-0.5 rounded-lg border-0 shadow-xs">
                      Rejected
                    </Badge>
                  )}
                </div>

                {/* Bottom Duration & Age Band */}
                <div className="absolute bottom-2.5 inset-x-3 flex items-center justify-between text-white text-[11px] font-semibold">
                  <span className="bg-black/60 backdrop-blur-md px-2 py-0.5 rounded-md border border-white/10 flex items-center gap-1">
                    <Clock className="h-3 w-3 text-primary" />
                    {formatDuration(video.durationSec)}
                  </span>
                  <span className="bg-black/60 backdrop-blur-md px-2 py-0.5 rounded-md border border-white/10">
                    {formatAgeBand(video.ageBand)}
                  </span>
                </div>
              </div>

              {/* Card Body */}
              <div className="p-4 flex-1 flex flex-col justify-between space-y-3">
                <div className="space-y-1.5">
                  <h4
                    onClick={() => setSelectedVideo(video)}
                    className="font-extrabold text-sm text-foreground line-clamp-1 hover:text-primary cursor-pointer transition"
                    title={video.title}
                  >
                    {video.title}
                  </h4>
                  <p className="text-xs text-muted-foreground line-clamp-2 leading-relaxed">
                    {video.description || "No description provided."}
                  </p>
                </div>

                {/* Creator & Meta */}
                <div className="pt-2 border-t border-border/60 flex items-center justify-between">
                  <div className="flex items-center gap-2 min-w-0">
                    <div className="h-7 w-7 rounded-full bg-secondary flex items-center justify-center text-xs font-bold text-foreground shrink-0 border border-border/50">
                      <User className="h-3.5 w-3.5 text-muted-foreground" />
                    </div>
                    <span className="text-xs font-semibold text-foreground/90 truncate">
                      {video.creator.displayName}
                    </span>
                  </div>

                  <span className="text-[11px] text-muted-foreground shrink-0">
                    {new Date(video.createdAt).toLocaleDateString("en-US", {
                      month: "short",
                      day: "numeric",
                    })}
                  </span>
                </div>

                {/* Video Performance Stats Row */}
                <div className="flex items-center justify-between text-[11px] text-muted-foreground bg-muted/40 px-2.5 py-1.5 rounded-xl border border-border/40">
                  <span className="flex items-center gap-1 font-semibold text-foreground/80">
                    <Eye className="h-3 w-3 text-blue-500" />
                    {video.viewsCount ?? 0}
                  </span>
                  <span className="flex items-center gap-1 font-semibold text-foreground/80">
                    <Clock className="h-3 w-3 text-amber-500" />
                    {video.totalWatchHours ?? 0}h
                  </span>
                  <span className="flex items-center gap-1 font-semibold text-foreground/80">
                    <Heart className="h-3 w-3 text-rose-500" />
                    {video.likesCount ?? 0}
                  </span>
                  {(video.reportsCount ?? 0) > 0 && (
                    <span className="flex items-center gap-1 font-bold text-red-500">
                      <AlertTriangle className="h-3 w-3 text-red-500" />
                      {video.reportsCount}
                    </span>
                  )}
                </div>

                {/* Action Buttons */}
                <div className="pt-1 flex items-center gap-2">
                  <Button
                    onClick={() => setSelectedVideo(video)}
                    className="flex-1 bg-secondary hover:bg-primary hover:text-primary-foreground text-foreground text-xs font-bold py-2 rounded-2xl border border-border/60 transition-all flex items-center justify-center gap-1.5 cursor-pointer"
                  >
                    <Eye className="h-3.5 w-3.5" />
                    Review & Play
                  </Button>
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={(e) => handleOpenEditVideo(video, e)}
                    className="rounded-2xl border-border/70 hover:border-primary/50 text-muted-foreground hover:text-primary h-9 w-9 p-0"
                    title="Edit Metadata"
                  >
                    <Pencil className="h-3.5 w-3.5" />
                  </Button>
                </div>
              </div>
            </div>
          ))}
        </div>
      )}

      {/* Table Mode */}
      {viewMode === "table" && filteredVideos.length > 0 && (
        <div className="bg-card rounded-3xl border border-border/70 overflow-hidden shadow-xs">
          <div className="overflow-x-auto">
            <table className="w-full text-left border-collapse text-sm">
              <thead>
                <tr className="border-b border-border/60 bg-muted/30 text-xs font-bold text-muted-foreground uppercase tracking-wider">
                  <th className="py-3 px-4">Video</th>
                  <th className="py-3 px-4">Creator</th>
                  <th className="py-3 px-4">Age Band</th>
                  <th className="py-3 px-4">Engagement & Stats</th>
                  <th className="py-3 px-4">Status</th>
                  <th className="py-3 px-4">Date</th>
                  <th className="py-3 px-4 text-right">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border/50">
                {filteredVideos.map((video) => (
                  <tr
                    key={video.id}
                    onClick={() => setSelectedVideo(video)}
                    className="hover:bg-muted/40 cursor-pointer transition group"
                  >
                    <td className="py-3 px-4">
                      <div className="flex items-center gap-3">
                        <div className="relative h-12 w-20 rounded-xl overflow-hidden bg-muted shrink-0 border border-border/60">
                          <img
                            src={video.thumbnailUrl || DEFAULT_POSTER}
                            alt={video.title}
                            onError={handleImageError}
                            className="w-full h-full object-cover"
                          />
                          <div className="absolute inset-0 bg-black/30 group-hover:bg-black/10 flex items-center justify-center transition">
                            <Play className="h-3.5 w-3.5 text-white fill-white" />
                          </div>
                        </div>
                        <div className="min-w-0">
                          <p className="font-bold text-sm text-foreground truncate max-w-xs group-hover:text-primary transition">
                            {video.title}
                          </p>
                          <p className="text-xs text-muted-foreground">
                            {formatDuration(video.durationSec)}
                          </p>
                        </div>
                      </div>
                    </td>

                    <td className="py-3 px-4 text-xs font-semibold text-foreground/90">
                      {video.creator.displayName}
                    </td>

                    <td className="py-3 px-4 text-xs">
                      <Badge variant="outline" className="bg-secondary/70 border-border/60 font-medium">
                        {formatAgeBand(video.ageBand)}
                      </Badge>
                    </td>

                    <td className="py-3 px-4">
                      <div className="flex items-center gap-3 text-xs font-semibold text-foreground/80">
                        <span className="flex items-center gap-1" title="Views">
                          <Eye className="h-3.5 w-3.5 text-blue-500" />
                          {video.viewsCount ?? 0}
                        </span>
                        <span className="flex items-center gap-1" title="Watch Hours">
                          <Clock className="h-3.5 w-3.5 text-amber-500" />
                          {video.totalWatchHours ?? 0}h
                        </span>
                        <span className="flex items-center gap-1" title="Likes">
                          <Heart className="h-3.5 w-3.5 text-rose-500" />
                          {video.likesCount ?? 0}
                        </span>
                        {(video.reportsCount ?? 0) > 0 && (
                          <span className="flex items-center gap-1 text-red-500 font-bold" title="Safety Reports">
                            <AlertTriangle className="h-3.5 w-3.5" />
                            {video.reportsCount}
                          </span>
                        )}
                      </div>
                    </td>

                    <td className="py-3 px-4">
                      {video.status === "PENDING_REVIEW" && (
                        <Badge className="bg-amber-500/15 text-amber-600 dark:text-amber-400 border-amber-500/30 text-xs font-semibold rounded-lg">
                          Pending
                        </Badge>
                      )}
                      {video.status === "PUBLISHED" && (
                        <Badge className="bg-primary/20 text-[#2D5A07] dark:text-primary border-primary/40 text-xs font-semibold rounded-lg">
                          Published
                        </Badge>
                      )}
                      {video.status === "REJECTED" && (
                        <Badge className="bg-destructive/15 text-destructive border-destructive/30 text-xs font-semibold rounded-lg">
                          Rejected
                        </Badge>
                      )}
                    </td>

                    <td className="py-3 px-4 text-xs text-muted-foreground">
                      {new Date(video.createdAt).toLocaleDateString("en-US", {
                        month: "short",
                        day: "numeric",
                      })}
                    </td>

                    <td className="py-3 px-4 text-right">
                      <div className="flex items-center justify-end gap-1.5">
                        <Button
                          size="sm"
                          variant="ghost"
                          onClick={(e) => handleOpenEditVideo(video, e)}
                          className="h-8 w-8 p-0 text-muted-foreground hover:text-primary hover:bg-primary/10 rounded-xl"
                          title="Edit Video Metadata"
                        >
                          <Pencil className="h-3.5 w-3.5" />
                        </Button>
                        <Button
                          size="sm"
                          onClick={(e) => {
                            e.stopPropagation();
                            setSelectedVideo(video);
                          }}
                          className="bg-primary/15 hover:bg-primary text-primary-foreground dark:text-primary dark:hover:text-primary-foreground text-xs font-bold rounded-xl h-8 cursor-pointer"
                        >
                          Inspect
                        </Button>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Dedicated Video Review & Playback Modal */}
      <VideoReviewModal
        video={selectedVideo}
        isOpen={!!selectedVideo}
        onClose={() => setSelectedVideo(null)}
        onApprove={handleApprove}
        onReject={handleReject}
      />

      {/* Edit Video Metadata Dialog */}
      <Dialog open={!!editingVideo} onOpenChange={(open) => !open && setEditingVideo(null)}>
        <DialogContent className="sm:max-w-[480px] rounded-3xl">
          <form onSubmit={handleSaveVideoEdit}>
            <DialogHeader>
              <DialogTitle className="flex items-center gap-2">
                <Pencil className="h-5 w-5 text-primary" />
                Edit Video Details
              </DialogTitle>
              <DialogDescription>
                Modify video title, child age bracket, and publication status.
              </DialogDescription>
            </DialogHeader>

            <div className="space-y-4 py-4">
              <div className="space-y-1.5">
                <Label htmlFor="vid-title" className="text-xs font-semibold">Video Title</Label>
                <Input
                  id="vid-title"
                  value={editTitle}
                  onChange={(e) => setEditTitle(e.target.value)}
                  className="rounded-xl"
                  required
                />
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="vid-desc" className="text-xs font-semibold">Description</Label>
                <textarea
                  id="vid-desc"
                  rows={3}
                  value={editDescription}
                  onChange={(e) => setEditDescription(e.target.value)}
                  className="w-full p-3 rounded-xl border border-input bg-background text-sm font-medium focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-ring"
                  placeholder="Video storyline and educational takeaways..."
                />
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="vid-age" className="text-xs font-semibold">Target Age Bracket</Label>
                  <select
                    id="vid-age"
                    value={editAgeBand}
                    onChange={(e) => setEditAgeBand(e.target.value)}
                    className="w-full h-9 px-3 rounded-xl border border-input bg-background text-sm font-medium"
                  >
                    <option value="TODDLER">Toddler (Age 0-3)</option>
                    <option value="PRESCHOOL">Preschool (Age 4-6)</option>
                    <option value="SCHOOL_AGE">School Age (Age 7-9)</option>
                    <option value="PRE_TEEN">Pre-Teen (Age 10-12)</option>
                  </select>
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="vid-status" className="text-xs font-semibold">Publication Status</Label>
                  <select
                    id="vid-status"
                    value={editVideoStatus}
                    onChange={(e) => setEditVideoStatus(e.target.value)}
                    className="w-full h-9 px-3 rounded-xl border border-input bg-background text-sm font-medium"
                  >
                    <option value="PENDING_REVIEW">Pending Review</option>
                    <option value="PUBLISHED">Published</option>
                    <option value="REJECTED">Rejected</option>
                  </select>
                </div>
              </div>
            </div>

            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setEditingVideo(null)}
                className="rounded-xl"
              >
                Cancel
              </Button>
              <Button
                type="submit"
                disabled={isSavingVideoEdit}
                className="rounded-xl bg-primary text-primary-foreground font-bold hover:bg-primary/90"
              >
                {isSavingVideoEdit ? <Loader2 className="h-4 w-4 animate-spin mr-1.5" /> : null}
                Save Changes
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </div>
  );
}
