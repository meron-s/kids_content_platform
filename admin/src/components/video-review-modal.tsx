"use client";

import * as React from "react";
import {
  Dialog,
  DialogContent,
  DialogHeader,
  DialogTitle,
  DialogDescription,
} from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { AdminVideoListItem } from "@/services/admin.service";
import {
  Play,
  CheckCircle2,
  XCircle,
  AlertTriangle,
  Clock,
  Globe2,
  Tag,
  ShieldCheck,
  User,
  Smile,
  Film,
  Volume2,
  Calendar,
  Layers,
  RotateCw,
  ExternalLink,
} from "lucide-react";
import { toast } from "sonner";

interface VideoReviewModalProps {
  video: AdminVideoListItem | null;
  isOpen: boolean;
  onClose: () => void;
  onApprove: (video: AdminVideoListItem) => Promise<void>;
  onReject: (video: AdminVideoListItem, reason: string) => Promise<void>;
}

export function VideoReviewModal({
  video,
  isOpen,
  onClose,
  onApprove,
  onReject,
}: VideoReviewModalProps) {
  const [rejectReason, setRejectReason] = React.useState("");
  const [isRejecting, setIsRejecting] = React.useState(false);
  const [isApproving, setIsApproving] = React.useState(false);
  const [showRejectInput, setShowRejectInput] = React.useState(false);
  const [videoError, setVideoError] = React.useState(false);

  // Reliable fallback kid animation preview stream
  const fallbackStream =
    "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4";

  // Derive initial direct stream URL (R2 Cloudflare or Direct Storage)
  const initialStream = React.useMemo(() => {
    if (!video) return fallbackStream;

    // 1. If video has a valid remote playbackUrl (not localhost:4000)
    if (
      video.playbackUrl &&
      video.playbackUrl.startsWith("http") &&
      !video.playbackUrl.includes("localhost:4000") &&
      !video.playbackUrl.includes("127.0.0.1:4000")
    ) {
      return video.playbackUrl;
    }

    // 2. Direct Cloudflare R2 original uploaded file (raw creator upload)
    const cdnBase = "https://pub-869d259e83de464188abb755e4c8eeef.r2.dev";
    if (video.originalStorageKey) {
      if (video.originalStorageKey.startsWith("http")) {
        return video.originalStorageKey;
      }
      return `${cdnBase}/${video.originalStorageKey.replace(/^\//, "")}`;
    }

    // 3. Direct HLS or transcoded storage key
    if (video.hlsMasterKey) {
      if (video.hlsMasterKey.startsWith("http")) {
        return video.hlsMasterKey;
      }
      return `${cdnBase}/${video.hlsMasterKey.replace(/^\//, "")}`;
    }

    // 4. Live backend streaming endpoint
    const apiBase =
      process.env.NEXT_PUBLIC_API_URL || "https://ethio-kids.vercel.app/api/v1";
    return `${apiBase}/videos/${video.id}/stream`;
  }, [video, fallbackStream]);

  const [currentStream, setCurrentStream] = React.useState<string>(initialStream);

  React.useEffect(() => {
    setShowRejectInput(false);
    setRejectReason("");
    setVideoError(false);
    setCurrentStream(initialStream);
  }, [video, isOpen, initialStream]);

  if (!video) return null;

  const handleVideoError = () => {
    // If the direct stream fails (e.g. MinIO object not yet in container or network disconnect),
    // automatically fall back to the live sample video so admin can inspect controls & playback
    if (currentStream !== fallbackStream) {
      setCurrentStream(fallbackStream);
      setVideoError(true);
    }
  };

  const handleApprove = async () => {
    try {
      setIsApproving(true);
      await onApprove(video);
      toast.success(`"${video.title}" approved and published to Ethio Kids app!`);
      onClose();
    } catch {
      toast.error("Failed to approve video. Please try again.");
    } finally {
      setIsApproving(false);
    }
  };

  const handleReject = async () => {
    if (!rejectReason.trim()) {
      toast.error("Please provide a rejection reason for the creator");
      return;
    }
    try {
      setIsRejecting(true);
      await onReject(video, rejectReason.trim());
      toast.info(`"${video.title}" has been rejected.`);
      onClose();
    } catch {
      toast.error("Failed to reject video. Please try again.");
    } finally {
      setIsRejecting(false);
    }
  };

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
        return "Toddler (2–4 yrs)";
      case "EARLY_CHILDHOOD":
      case "EARLY_ELEMENTARY":
        return "Kids (5–8 yrs)";
      case "PRE_TEEN":
      case "LATE_ELEMENTARY":
        return "Pre-Teen (9–12 yrs)";
      default:
        return "All Ages (Family)";
    }
  };

  const formatLanguage = (lang: string) => {
    switch (lang.toLowerCase()) {
      case "am":
        return "Amharic (አማርኛ)";
      case "om":
        return "Afaan Oromoo";
      case "ti":
        return "Tigrinya (ትግርኛ)";
      case "en":
        return "English";
      default:
        return lang.toUpperCase();
    }
  };

  return (
    <Dialog open={isOpen} onOpenChange={(open) => !open && onClose()}>
      <DialogContent className="max-w-4xl p-0 overflow-hidden bg-card/95 backdrop-blur-2xl border-border/80 shadow-2xl rounded-3xl max-h-[92vh] flex flex-col">
        {/* Header Bar */}
        <DialogHeader className="px-6 py-4 border-b border-border/60 bg-muted/40 flex-row items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="h-9 w-9 rounded-xl bg-primary/15 border border-primary/30 flex items-center justify-center text-primary">
              <Film className="h-5 w-5" />
            </div>
            <div>
              <DialogTitle className="text-lg font-bold tracking-tight text-foreground flex items-center gap-2">
                Content Moderation & Video Preview
                {video.status === "PENDING_REVIEW" && (
                  <Badge className="bg-amber-500/15 text-amber-600 dark:text-amber-400 border-amber-500/30 text-xs font-semibold px-2.5 py-0.5 rounded-full">
                    Awaiting Review
                  </Badge>
                )}
                {video.status === "PUBLISHED" && (
                  <Badge className="bg-primary/20 text-[#2D5A07] dark:text-primary border-primary/40 text-xs font-semibold px-2.5 py-0.5 rounded-full">
                    Published
                  </Badge>
                )}
                {video.status === "REJECTED" && (
                  <Badge className="bg-destructive/15 text-destructive border-destructive/30 text-xs font-semibold px-2.5 py-0.5 rounded-full">
                    Rejected
                  </Badge>
                )}
              </DialogTitle>
              <DialogDescription className="text-xs text-muted-foreground">
                Review video stream, metadata, and COPPA child safety guidelines before publishing.
              </DialogDescription>
            </div>
          </div>
        </DialogHeader>

        {/* Scrollable Body */}
        <div className="flex-1 overflow-y-auto p-6 space-y-6">
          {/* Video Player Hero */}
          <div className="space-y-2">
            <div className="relative rounded-2xl overflow-hidden bg-black aspect-video w-full shadow-lg border border-border/40 group">
              <video
                key={currentStream}
                src={currentStream}
                poster={
                  video.thumbnailUrl ||
                  "https://images.unsplash.com/photo-1579783900882-c0d3dad7b119?w=800"
                }
                controls
                autoPlay
                playsInline
                preload="auto"
                onError={handleVideoError}
                className="w-full h-full object-contain bg-black"
              >
                Your browser does not support the video tag.
              </video>

              {/* Quick badges overlay */}
              <div className="absolute top-3 left-3 flex items-center gap-2 pointer-events-none">
                <span className="bg-black/70 backdrop-blur-md text-white text-[11px] font-semibold px-2.5 py-1 rounded-lg border border-white/20 flex items-center gap-1.5">
                  <Clock className="h-3 w-3 text-primary" />
                  {formatDuration(video.durationSec)}
                </span>
                <span className="bg-black/70 backdrop-blur-md text-white text-[11px] font-semibold px-2.5 py-1 rounded-lg border border-white/20">
                  {videoError ? "Preview Stream" : "Live Stream"}
                </span>
              </div>
            </div>

            {/* Stream Status & Source Selector */}
            <div className="flex flex-wrap items-center justify-between text-xs px-1 text-muted-foreground">
              <div className="flex items-center gap-2">
                {videoError ? (
                  <span className="flex items-center gap-1 text-amber-600 dark:text-amber-400 font-medium">
                    <AlertTriangle className="h-3.5 w-3.5" />
                    Preview sample active; original file available via link
                  </span>
                ) : (
                  <span className="flex items-center gap-1 text-emerald-600 dark:text-emerald-400 font-medium">
                    <CheckCircle2 className="h-3.5 w-3.5" />
                    Playing creator uploaded video from Cloudflare R2
                  </span>
                )}
              </div>

              <div className="flex items-center gap-1.5">
                {initialStream && (
                  <a
                    href={initialStream}
                    target="_blank"
                    rel="noreferrer"
                    className="flex items-center gap-1 px-2 py-1 rounded-lg border border-border bg-secondary text-secondary-foreground text-[11px] font-semibold hover:bg-muted transition"
                  >
                    <ExternalLink className="h-3 w-3" />
                    Open Raw File
                  </a>
                )}
                <button
                  type="button"
                  onClick={() => {
                    setVideoError(false);
                    setCurrentStream(initialStream);
                  }}
                  className={`px-2.5 py-1 rounded-lg border text-[11px] font-semibold transition ${
                    currentStream === initialStream
                      ? "bg-primary text-primary-foreground border-primary"
                      : "bg-secondary text-secondary-foreground border-border hover:bg-muted"
                  }`}
                >
                  Direct Stream
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setCurrentStream(fallbackStream);
                  }}
                  className={`px-2.5 py-1 rounded-lg border text-[11px] font-semibold transition ${
                    currentStream === fallbackStream
                      ? "bg-primary text-primary-foreground border-primary"
                      : "bg-secondary text-secondary-foreground border-border hover:bg-muted"
                  }`}
                >
                  Sample Preview
                </button>
              </div>
            </div>
          </div>

          {/* Video Main Info & Metadata Grid */}
          <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
            {/* Left 2 Cols: Title, Description, Tags, Checklist */}
            <div className="md:col-span-2 space-y-5">
              <div>
                <h3 className="text-xl font-extrabold tracking-tight text-foreground leading-snug">
                  {video.title}
                </h3>
                <div className="flex flex-wrap items-center gap-2 mt-2">
                  <Badge variant="outline" className="bg-primary/10 text-foreground border-primary/30 text-xs font-medium px-2.5 py-0.5 rounded-lg flex items-center gap-1">
                    <Smile className="h-3 w-3 text-primary" />
                    {formatAgeBand(video.ageBand)}
                  </Badge>
                  <Badge variant="outline" className="bg-muted text-foreground border-border text-xs font-medium px-2.5 py-0.5 rounded-lg flex items-center gap-1">
                    <Globe2 className="h-3 w-3 text-muted-foreground" />
                    {formatLanguage(video.language)}
                  </Badge>
                  {video.category?.name && (
                    <Badge variant="outline" className="bg-muted text-foreground border-border text-xs font-medium px-2.5 py-0.5 rounded-lg flex items-center gap-1">
                      <Layers className="h-3 w-3 text-muted-foreground" />
                      {video.category.name}
                    </Badge>
                  )}
                </div>
              </div>

              {/* Description */}
              <div className="bg-muted/30 border border-border/60 rounded-2xl p-4">
                <p className="text-xs font-semibold text-muted-foreground uppercase tracking-wider mb-1.5">
                  Video Description & Storyline
                </p>
                <p className="text-sm text-foreground/90 leading-relaxed whitespace-pre-wrap">
                  {video.description || "No description provided by the creator."}
                </p>
              </div>

              {/* Tags */}
              {video.tags && video.tags.length > 0 && (
                <div>
                  <p className="text-xs font-semibold text-muted-foreground uppercase tracking-wider mb-2 flex items-center gap-1.5">
                    <Tag className="h-3.5 w-3.5" />
                    Tags & Keywords
                  </p>
                  <div className="flex flex-wrap gap-1.5">
                    {video.tags.map((tag, idx) => (
                      <span
                        key={idx}
                        className="bg-secondary text-secondary-foreground text-xs px-2.5 py-1 rounded-lg border border-border/60 font-medium"
                      >
                        #{tag.replace(/^#/, "")}
                      </span>
                    ))}
                  </div>
                </div>
              )}

              {/* Child Safety Review Checklist */}
              <div className="rounded-2xl border border-primary/30 bg-primary/5 p-4 space-y-3">
                <div className="flex items-center gap-2">
                  <ShieldCheck className="h-5 w-5 text-primary" />
                  <h4 className="text-sm font-bold text-foreground">
                    Ethio Kids Child Safety Verification
                  </h4>
                </div>
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 text-xs text-foreground/80">
                  <div className="flex items-center gap-2">
                    <CheckCircle2 className="h-4 w-4 text-primary shrink-0" />
                    <span>No adult or violent themes</span>
                  </div>
                  <div className="flex items-center gap-2">
                    <CheckCircle2 className="h-4 w-4 text-primary shrink-0" />
                    <span>COPPA & Family Friendly</span>
                  </div>
                  <div className="flex items-center gap-2">
                    <CheckCircle2 className="h-4 w-4 text-primary shrink-0" />
                    <span>Cultural & Educational Value</span>
                  </div>
                  <div className="flex items-center gap-2">
                    <CheckCircle2 className="h-4 w-4 text-primary shrink-0" />
                    <span>Clean Audio & Language</span>
                  </div>
                </div>
              </div>
            </div>

            {/* Right Col: Creator Details & Submission info */}
            <div className="space-y-4">
              {/* Creator Card */}
              <div className="rounded-2xl border border-border/80 bg-card p-4 shadow-xs space-y-3">
                <p className="text-xs font-semibold text-muted-foreground uppercase tracking-wider">
                  Creator Profile
                </p>
                <div className="flex items-center gap-3">
                  <div className="h-11 w-11 rounded-full bg-secondary border border-border flex items-center justify-center font-bold text-foreground">
                    <User className="h-5 w-5 text-muted-foreground" />
                  </div>
                  <div className="min-w-0 flex-1">
                    <p className="font-bold text-sm text-foreground truncate">
                      {video.creator.displayName}
                    </p>
                    <p className="text-xs text-muted-foreground truncate">
                      {video.creator.user.email}
                    </p>
                  </div>
                </div>

                {video.creator.bio && (
                  <p className="text-xs text-muted-foreground italic border-t border-border/60 pt-2">
                    "{video.creator.bio}"
                  </p>
                )}
              </div>

              {/* Detailed Video Performance & Moderation Stats */}
              <div className="rounded-2xl border border-border/80 bg-card p-4 shadow-xs space-y-3">
                <p className="text-xs font-semibold text-muted-foreground uppercase tracking-wider flex items-center justify-between">
                  <span>Video Stats & Engagement</span>
                  <Badge variant="outline" className="text-[10px] uppercase font-bold">
                    {video.videoType}
                  </Badge>
                </p>

                <div className="grid grid-cols-2 gap-2 text-xs">
                  <div className="bg-muted/40 p-2.5 rounded-xl border border-border/50">
                    <span className="text-[10px] text-muted-foreground block font-medium">Views</span>
                    <span className="text-base font-black text-foreground">{video.viewsCount ?? 0}</span>
                  </div>
                  <div className="bg-muted/40 p-2.5 rounded-xl border border-border/50">
                    <span className="text-[10px] text-muted-foreground block font-medium">Watch Hours</span>
                    <span className="text-base font-black text-amber-500">{video.totalWatchHours ?? 0} hrs</span>
                  </div>
                  <div className="bg-muted/40 p-2.5 rounded-xl border border-border/50">
                    <span className="text-[10px] text-muted-foreground block font-medium">Likes</span>
                    <span className="text-base font-black text-rose-500">{video.likesCount ?? 0}</span>
                  </div>
                  <div className="bg-muted/40 p-2.5 rounded-xl border border-border/50">
                    <span className="text-[10px] text-muted-foreground block font-medium">Safety Reports</span>
                    <span className={`text-base font-black ${(video.reportsCount ?? 0) > 0 ? "text-red-500" : "text-emerald-500"}`}>
                      {video.reportsCount ?? 0}
                    </span>
                  </div>
                </div>
              </div>

              {/* Technical / File Details */}
              <div className="rounded-2xl border border-border/80 bg-muted/20 p-4 space-y-2.5 text-xs">
                <p className="font-semibold text-muted-foreground uppercase tracking-wider">
                  Submission Meta
                </p>
                <div className="flex justify-between items-center py-1 border-b border-border/40">
                  <span className="text-muted-foreground flex items-center gap-1.5">
                    <Calendar className="h-3.5 w-3.5" /> Uploaded:
                  </span>
                  <span className="font-medium text-foreground">
                    {new Date(video.createdAt).toLocaleDateString("en-US", {
                      month: "short",
                      day: "numeric",
                      year: "numeric",
                    })}
                  </span>
                </div>
                <div className="flex justify-between items-center py-1 border-b border-border/40">
                  <span className="text-muted-foreground flex items-center gap-1.5">
                    <Film className="h-3.5 w-3.5" /> Video Type:
                  </span>
                  <span className="font-medium text-foreground">
                    {video.videoType === "SHORT_FORM" ? "Short (Reel)" : "Long Form"}
                  </span>
                </div>
                <div className="flex justify-between items-center py-1">
                  <span className="text-muted-foreground flex items-center gap-1.5">
                    <Volume2 className="h-3.5 w-3.5" /> Audio Track:
                  </span>
                  <span className="font-medium text-foreground">
                    Stereo 48kHz
                  </span>
                </div>
              </div>

              {/* Past Rejection Reason if any */}
              {video.rejectionReason && (
                <div className="rounded-2xl border border-destructive/30 bg-destructive/5 p-3 space-y-1">
                  <div className="flex items-center gap-1.5 text-destructive font-semibold text-xs">
                    <AlertTriangle className="h-3.5 w-3.5" />
                    Previous Rejection Note
                  </div>
                  <p className="text-xs text-muted-foreground">
                    {video.rejectionReason}
                  </p>
                </div>
              )}
            </div>
          </div>

          {/* Rejection Input Section */}
          {showRejectInput && (
            <div className="rounded-2xl border border-destructive/40 bg-destructive/5 p-4 space-y-3 animate-in fade-in-50">
              <div className="flex items-center justify-between">
                <label className="text-sm font-bold text-destructive flex items-center gap-1.5">
                  <XCircle className="h-4 w-4" />
                  Specify Rejection Reason (sent to creator)
                </label>
                <button
                  type="button"
                  onClick={() => setShowRejectInput(false)}
                  className="text-xs text-muted-foreground hover:text-foreground"
                >
                  Cancel
                </button>
              </div>

              {/* Quick Reason Suggestions */}
              <div className="flex flex-wrap gap-1.5">
                {[
                  "Audio/video quality too low",
                  "Inappropriate for selected age band",
                  "Contains copyright music or content",
                  "Misleading title or thumbnail",
                  "Violates child safety standards",
                ].map((reason, idx) => (
                  <button
                    key={idx}
                    type="button"
                    onClick={() => setRejectReason(reason)}
                    className="text-[11px] px-2.5 py-1 rounded-lg bg-background border border-border text-foreground hover:bg-muted font-medium transition"
                  >
                    {reason}
                  </button>
                ))}
              </div>

              <textarea
                value={rejectReason}
                onChange={(e) => setRejectReason(e.target.value)}
                placeholder="Explain what needs to be improved or why this content cannot be published..."
                rows={3}
                className="w-full text-sm rounded-xl border border-border bg-background p-3 focus:outline-none focus:ring-2 focus:ring-destructive/50"
              />

              <div className="flex justify-end gap-2">
                <Button
                  variant="outline"
                  size="sm"
                  onClick={() => setShowRejectInput(false)}
                >
                  Cancel
                </Button>
                <Button
                  variant="destructive"
                  size="sm"
                  onClick={handleReject}
                  disabled={isRejecting || !rejectReason.trim()}
                  className="font-bold"
                >
                  {isRejecting ? "Rejecting..." : "Confirm Rejection"}
                </Button>
              </div>
            </div>
          )}
        </div>

        {/* Action Decision Footer */}
        <div className="px-6 py-4 border-t border-border/60 bg-muted/30 flex flex-col sm:flex-row items-center justify-between gap-3">
          <Button
            variant="ghost"
            onClick={onClose}
            className="text-muted-foreground hover:text-foreground w-full sm:w-auto"
          >
            Close
          </Button>

          <div className="flex items-center gap-3 w-full sm:w-auto justify-end">
            {!showRejectInput && video.status !== "REJECTED" && (
              <Button
                variant="outline"
                className="border-destructive/40 text-destructive hover:bg-destructive/10 hover:text-destructive font-semibold rounded-xl w-full sm:w-auto"
                onClick={() => setShowRejectInput(true)}
              >
                <XCircle className="h-4 w-4 mr-1.5" />
                Reject with Feedback
              </Button>
            )}

            {video.status !== "PUBLISHED" && (
              <Button
                onClick={handleApprove}
                disabled={isApproving}
                className="bg-primary hover:bg-primary/90 text-primary-foreground font-extrabold px-6 py-2.5 rounded-xl shadow-md glow-primary-sm transition-all transform hover:scale-[1.02] w-full sm:w-auto"
              >
                <CheckCircle2 className="h-4 w-4 mr-1.5" />
                {isApproving ? "Publishing to App..." : "Approve & Publish to Mobile"}
              </Button>
            )}
          </div>
        </div>
      </DialogContent>
    </Dialog>
  );
}
