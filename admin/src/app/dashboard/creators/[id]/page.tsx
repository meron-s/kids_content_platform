"use client";

import React, { useEffect, useState, use } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { adminService, AdminCreatorListItem } from "@/services/admin.service";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import {
  Building,
  ArrowLeft,
  Mail,
  Phone,
  Calendar,
  CreditCard,
  Video,
  Eye,
  CheckCircle2,
  XCircle,
  Loader2,
  AlertCircle,
  Sparkles,
  Play,
  Film,
  Pencil,
} from "lucide-react";
import { toast } from "sonner";

export default function CreatorDetailPage({
  params,
}: {
  params: Promise<{ id: string }>;
}) {
  const { id } = use(params);
  const router = useRouter();

  const [creator, setCreator] = useState<any>(null);
  const [isLoading, setIsLoading] = useState(true);
  const [processingAction, setProcessingAction] = useState(false);

  // Edit Studio modal state
  const [isEditOpen, setIsEditOpen] = useState(false);
  const [editDisplayName, setEditDisplayName] = useState("");
  const [editBio, setEditBio] = useState("");
  const [editPaymentPref, setEditPaymentPref] = useState<"TELEBIRR" | "CBE_BIRR">("TELEBIRR");
  const [editPaymentAccount, setEditPaymentAccount] = useState("");
  const [editPaymentPhone, setEditPaymentPhone] = useState("");
  const [editStatus, setEditStatus] = useState("PENDING_REVIEW");
  const [isSavingEdit, setIsSavingEdit] = useState(false);

  const openEditModal = () => {
    if (!creator) return;
    setEditDisplayName(creator.displayName || "");
    setEditBio(creator.bio || "");
    const pref = String(creator.paymentPref || "TELEBIRR").toUpperCase();
    setEditPaymentPref(pref.includes("CBE") ? "CBE_BIRR" : "TELEBIRR");
    setEditPaymentAccount(creator.paymentAccount || "");
    setEditPaymentPhone(creator.paymentPhone || "");
    setEditStatus(creator.status || "PENDING_REVIEW");
    setIsEditOpen(true);
  };

  const handleSaveEdit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!creator) return;
    setIsSavingEdit(true);
    try {
      await adminService.updateCreator(creator.id, {
        displayName: editDisplayName.trim(),
        bio: editBio.trim(),
        paymentPref: editPaymentPref,
        paymentAccount: editPaymentAccount.trim() || undefined,
        paymentPhone: editPaymentPhone.trim() || undefined,
        status: editStatus as any,
      });
      toast.success(`Studio "${editDisplayName.trim()}" updated successfully`);
      setIsEditOpen(false);
      fetchCreator();
    } catch (err: any) {
      toast.error(err?.message || "Failed to update studio");
    } finally {
      setIsSavingEdit(false);
    }
  };

  const fetchCreator = async () => {
    setIsLoading(true);
    try {
      const data = await adminService.getCreator(id);
      setCreator(data);
    } catch (err: any) {
      toast.error(err.message || "Failed to load creator studio details");
    } finally {
      setIsLoading(false);
    }
  };

  useEffect(() => {
    fetchCreator();
  }, [id]);

  const handleApprove = async () => {
    if (!creator) return;
    setProcessingAction(true);
    try {
      await adminService.approveCreator(creator.id);
      toast.success(`Creator Studio "${creator.displayName}" approved successfully`);
      fetchCreator();
    } catch {
      toast.error("Failed to approve creator");
    } finally {
      setProcessingAction(false);
    }
  };

  const handleReject = async () => {
    if (!creator) return;
    const reason = window.prompt("Reason for rejecting creator studio:", "Incomplete studio identity documents");
    if (!reason) return;

    setProcessingAction(true);
    try {
      await adminService.rejectCreator(creator.id, reason);
      toast.info(`Creator Studio "${creator.displayName}" has been rejected`);
      fetchCreator();
    } catch {
      toast.error("Failed to reject creator");
    } finally {
      setProcessingAction(false);
    }
  };

  if (isLoading) {
    return (
      <div className="flex flex-col items-center justify-center p-24 text-center space-y-3">
        <Loader2 className="h-8 w-8 animate-spin text-primary" />
        <p className="text-xs text-muted-foreground font-semibold">Loading studio details...</p>
      </div>
    );
  }

  if (!creator) {
    return (
      <div className="p-12 text-center space-y-4">
        <AlertCircle className="h-12 w-12 text-destructive mx-auto" />
        <h2 className="text-xl font-bold">Creator Studio Not Found</h2>
        <Button onClick={() => router.push("/dashboard/creators")} variant="outline">
          Back to Creators Directory
        </Button>
      </div>
    );
  }

  const videos = creator.videos || [];
  const monetization = creator.monetization;
  const totalViews =
    monetization?.totalViews ??
    videos.reduce((acc: number, v: any) => acc + (v.viewsCount || 0), 0);

  return (
    <div className="space-y-6 max-w-6xl mx-auto pb-12">
      {/* Top Navigation */}
      <div className="flex items-center justify-between">
        <Link
          href="/dashboard/creators"
          className="inline-flex items-center text-xs font-bold text-muted-foreground hover:text-foreground transition gap-1.5"
        >
          <ArrowLeft className="h-4 w-4" />
          Back to Content Creators Directory
        </Link>

        <div className="flex items-center gap-2 flex-wrap">
          <Button
            size="sm"
            variant="outline"
            onClick={openEditModal}
            className="text-xs font-bold rounded-xl h-9 px-4 cursor-pointer"
          >
            <Pencil className="h-3.5 w-3.5 mr-1.5 text-primary" />
            Edit Studio
          </Button>

          <Link href="/dashboard/payouts">
            <Button
              size="sm"
              className="bg-primary hover:bg-primary/90 text-primary-foreground text-xs font-bold rounded-xl h-9 px-4 cursor-pointer shadow-xs"
            >
              <CreditCard className="h-3.5 w-3.5 mr-1.5" />
              Calculate & Pay Studio
            </Button>
          </Link>

          {creator.status !== "APPROVED" && (
            <Button
              size="sm"
              disabled={processingAction}
              onClick={handleApprove}
              className="bg-primary hover:bg-primary/90 text-primary-foreground text-xs font-bold rounded-xl h-9 px-4 cursor-pointer shadow-xs"
            >
              {processingAction ? (
                <Loader2 className="h-3.5 w-3.5 animate-spin mr-1.5" />
              ) : (
                <>
                  <CheckCircle2 className="h-3.5 w-3.5 mr-1.5" />
                  Approve Studio
                </>
              )}
            </Button>
          )}

          {creator.status !== "REJECTED" && (
            <Button
              size="sm"
              variant="outline"
              disabled={processingAction}
              onClick={handleReject}
              className="border-destructive/30 text-destructive hover:bg-destructive/10 text-xs font-bold rounded-xl h-9 px-4 cursor-pointer"
            >
              {processingAction ? (
                <Loader2 className="h-3.5 w-3.5 animate-spin mr-1.5" />
              ) : (
                <>
                  <XCircle className="h-3.5 w-3.5 mr-1.5" />
                  Reject Studio
                </>
              )}
            </Button>
          )}
        </div>
      </div>

      {/* Main Studio Header Card */}
      <div className="bg-card/70 backdrop-blur-md p-6 rounded-3xl border border-border/80 shadow-xs flex flex-col md:flex-row items-start md:items-center justify-between gap-6">
        <div className="flex items-center gap-4">
          <div className="h-16 w-16 rounded-3xl bg-primary/20 text-[#2D5A07] dark:text-primary flex items-center justify-center font-black text-2xl border border-primary/30">
            <Building className="h-8 w-8" />
          </div>
          <div className="space-y-1">
            <div className="flex items-center gap-2.5 flex-wrap">
              <h1 className="text-2xl font-black text-foreground">{creator.displayName}</h1>
              {creator.status === "APPROVED" && (
                <Badge className="bg-primary/20 text-[#2D5A07] dark:text-primary border-primary/40 text-xs font-semibold rounded-lg px-2.5 py-0.5">
                  Approved Studio
                </Badge>
              )}
              {creator.status === "PENDING_REVIEW" && (
                <Badge className="bg-amber-500/15 text-amber-600 dark:text-amber-400 border-amber-500/30 text-xs font-semibold rounded-lg px-2.5 py-0.5">
                  Pending Verification
                </Badge>
              )}
              {creator.status === "REJECTED" && (
                <Badge className="bg-destructive/15 text-destructive border-destructive/30 text-xs font-semibold rounded-lg px-2.5 py-0.5">
                  Rejected Studio
                </Badge>
              )}
            </div>
            <p className="text-xs text-muted-foreground max-w-xl">
              {creator.bio || "No studio bio or company overview provided."}
            </p>
          </div>
        </div>

        {/* Contact Info Pills */}
        <div className="flex flex-col sm:flex-row md:flex-col gap-2 text-xs text-muted-foreground w-full md:w-auto">
          {creator.user?.email && (
            <div className="flex items-center gap-2 bg-secondary/50 px-3 py-1.5 rounded-xl border border-border/50">
              <Mail className="h-3.5 w-3.5 text-primary shrink-0" />
              <span className="font-medium text-foreground">{creator.user.email}</span>
            </div>
          )}
          {creator.user?.phone && (
            <div className="flex items-center gap-2 bg-secondary/50 px-3 py-1.5 rounded-xl border border-border/50">
              <Phone className="h-3.5 w-3.5 text-primary shrink-0" />
              <span className="font-medium text-foreground">{creator.user.phone}</span>
            </div>
          )}
          <div className="flex items-center gap-2 bg-secondary/50 px-3 py-1.5 rounded-xl border border-border/50">
            <Calendar className="h-3.5 w-3.5 text-primary shrink-0" />
            <span>
              Joined{" "}
              {new Date(creator.createdAt).toLocaleDateString("en-US", {
                month: "short",
                day: "numeric",
                year: "numeric",
              })}
            </span>
          </div>
        </div>
      </div>

      {/* Grid: Payout Information & Content Stats */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
        {/* Card 1: Payout Configuration */}
        <div className="bg-card/70 backdrop-blur-md p-6 rounded-3xl border border-border/80 shadow-xs space-y-4">
          <div className="flex items-center justify-between">
            <h3 className="text-sm font-black text-foreground flex items-center gap-2">
              <CreditCard className="h-4 w-4 text-primary" />
              Payout Preference
            </h3>
            <Badge variant="outline" className="bg-secondary/70 border-border/70 text-xs font-bold px-2.5 py-0.5 rounded-lg flex items-center gap-1.5">
              <img
                src={creator.paymentPref?.toUpperCase().includes("CBE") ? "/logos/cbe.jpeg" : "/logos/tele_birr.png"}
                alt={creator.paymentPref || "Telebirr"}
                className="h-4 w-4 rounded object-contain"
              />
              {creator.paymentPref?.toUpperCase().includes("CBE") ? "CBE" : "Telebirr"}
            </Badge>
          </div>

          <div className="space-y-3 pt-2 text-xs">
            <div className="p-3.5 rounded-2xl bg-secondary/40 border border-border/60 space-y-1">
              <p className="text-muted-foreground font-semibold">Account / Account Number</p>
              <p className="font-black text-sm text-foreground font-mono">
                {creator.paymentAccount || creator.paymentPhone || "Not configured yet"}
              </p>
            </div>

            {creator.paymentPhone && (
              <div className="p-3.5 rounded-2xl bg-secondary/40 border border-border/60 space-y-1">
                <p className="text-muted-foreground font-semibold">Registered Payout Phone</p>
                <p className="font-bold text-foreground">
                  {creator.paymentPhone}
                </p>
              </div>
            )}

            {creator.rejectionReason && (
              <div className="p-3.5 rounded-2xl bg-destructive/10 border border-destructive/30 space-y-1">
                <p className="text-destructive font-bold">Rejection Reason</p>
                <p className="text-xs text-destructive/90">{creator.rejectionReason}</p>
              </div>
            )}
          </div>
        </div>

        {/* Card 2: Total Videos Published */}
        <div className="bg-card/70 backdrop-blur-md p-6 rounded-3xl border border-border/80 shadow-xs flex flex-col justify-between">
          <div className="flex items-center justify-between">
            <h3 className="text-sm font-black text-foreground flex items-center gap-2">
              <Film className="h-4 w-4 text-primary" />
              Video Catalog
            </h3>
            <span className="text-xs font-bold text-muted-foreground">Uploaded</span>
          </div>

          <div className="my-6">
            <div className="text-4xl font-black text-foreground tracking-tight">
              {videos.length}
            </div>
            <p className="text-xs text-muted-foreground font-semibold mt-1">
              Total animation and story titles in library
            </p>
          </div>

          <div className="pt-3 border-t border-border/60 flex items-center justify-between text-xs font-bold">
            <span className="text-muted-foreground">Published</span>
            <span className="text-emerald-500 font-extrabold">
              {videos.filter((v: any) => v.status === "PUBLISHED").length} active
            </span>
          </div>
        </div>

        {/* Card 3: Total Studio Views */}
        <div className="bg-card/70 backdrop-blur-md p-6 rounded-3xl border border-border/80 shadow-xs flex flex-col justify-between">
          <div className="flex items-center justify-between">
            <h3 className="text-sm font-black text-foreground flex items-center gap-2">
              <Eye className="h-4 w-4 text-primary" />
              Audience Reach
            </h3>
            <span className="text-xs font-bold text-muted-foreground">Analytics</span>
          </div>

          <div className="my-6">
            <div className="text-4xl font-black text-foreground tracking-tight">
              {totalViews.toLocaleString()}
            </div>
            <p className="text-xs text-muted-foreground font-semibold mt-1">
              Total child impressions & video plays
            </p>
          </div>

          <div className="pt-3 border-t border-border/60 flex items-center justify-between text-xs font-bold">
            <span className="text-muted-foreground">Pending Review</span>
            <span className="text-amber-500 font-extrabold">
              {videos.filter((v: any) => v.status === "PENDING_REVIEW").length} pending
            </span>
          </div>
        </div>
      </div>

      {/* KYC Identity Documents Card */}
      <div className="bg-card/70 backdrop-blur-md p-6 rounded-3xl border border-border/80 shadow-xs space-y-4">
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
          <div>
            <h3 className="text-sm font-black text-foreground flex items-center gap-2">
              <Eye className="h-4 w-4 text-primary" />
              Uploaded KYC Verification Documents ({creator.documents?.length ?? 0})
            </h3>
            <p className="text-xs text-muted-foreground">
              Inspect creator-submitted identity documents before approving or verifying this studio.
            </p>
          </div>
          <Badge
            className={
              creator.status === "APPROVED"
                ? "bg-emerald-500/15 text-emerald-600 border-emerald-500/30 text-xs font-bold"
                : creator.status === "REJECTED"
                ? "bg-destructive/15 text-destructive border-destructive/30 text-xs font-bold"
                : "bg-amber-500/15 text-amber-600 border-amber-500/30 text-xs font-bold"
            }
          >
            {creator.status}
          </Badge>
        </div>

        {!creator.documents || creator.documents.length === 0 ? (
          <div className="p-6 rounded-2xl bg-secondary/40 border border-border/60 text-center text-xs text-muted-foreground font-semibold">
            No KYC identity documents have been uploaded by this creator yet.
          </div>
        ) : (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
            {creator.documents.map((doc: any) => {
              const isPdf = typeof doc.fileUrl === "string" && doc.fileUrl.toLowerCase().includes(".pdf");
              return (
                <div
                  key={doc.id}
                  className="rounded-2xl border border-border/70 bg-secondary/30 overflow-hidden flex flex-col"
                >
                  {isPdf ? (
                    <a
                      href={doc.fileUrl}
                      target="_blank"
                      rel="noreferrer"
                      className="h-44 flex flex-col items-center justify-center bg-muted/40 text-xs font-bold text-primary hover:underline p-4"
                    >
                      Open PDF Document
                    </a>
                  ) : (
                    <a href={doc.fileUrl} target="_blank" rel="noreferrer" className="block bg-black/5">
                      <img
                        src={doc.fileUrl}
                        alt={doc.documentType}
                        className="w-full h-44 object-cover hover:opacity-90 transition"
                      />
                    </a>
                  )}
                  <div className="p-3.5 space-y-1.5 text-xs">
                    <div className="flex items-center justify-between gap-2">
                      <span className="font-extrabold text-foreground">
                        {String(doc.documentType || "").replace(/_/g, " ")}
                      </span>
                      <Badge
                        variant="outline"
                        className={
                          doc.status === "VERIFIED"
                            ? "text-emerald-600 border-emerald-500/40"
                            : doc.status === "REJECTED"
                            ? "text-destructive border-destructive/40"
                            : "text-amber-600 border-amber-500/40"
                        }
                      >
                        {doc.status}
                      </Badge>
                    </div>
                    <p className="text-[11px] text-muted-foreground">
                      Uploaded {new Date(doc.createdAt).toLocaleString()}
                    </p>
                    {doc.rejectionReason && (
                      <p className="text-[11px] text-destructive font-semibold">
                        {doc.rejectionReason}
                      </p>
                    )}
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>

      {/* Monetization & Watch Hours Breakdown Card */}
      {monetization && (
        <div className="bg-card/70 backdrop-blur-md p-6 rounded-3xl border border-border/80 shadow-xs space-y-4">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
            <div>
              <h3 className="text-sm font-black text-foreground flex items-center gap-2">
                <Sparkles className="h-4 w-4 text-primary" />
                Monetization Eligibility & Payout Metrics
              </h3>
              <p className="text-xs text-muted-foreground">
                Minimum watch hours goal: {monetization.minWatchHoursRequired} hrs • Unpaid metrics eligible for Admin payout
              </p>
            </div>
            <Badge
              className={
                monetization.isMonetized
                  ? "bg-emerald-500/15 text-emerald-600 border-emerald-500/30 text-xs font-bold"
                  : "bg-amber-500/15 text-amber-600 border-amber-500/30 text-xs font-bold"
              }
            >
              {monetization.isMonetized ? "Monetized & Eligible" : "Below Threshold / Unverified"}
            </Badge>
          </div>

          <div className="grid grid-cols-2 sm:grid-cols-5 gap-4">
            <div className="p-3.5 rounded-2xl bg-secondary/40 border border-border/60">
              <p className="text-[11px] font-bold text-muted-foreground">Total Watch Hours</p>
              <p className="text-lg font-black text-foreground">
                {monetization.totalWatchHours.toFixed(2)} / {monetization.minWatchHoursRequired}h
              </p>
            </div>
            <div className="p-3.5 rounded-2xl bg-secondary/40 border border-border/60">
              <p className="text-[11px] font-bold text-muted-foreground">Above Threshold (Uncredited)</p>
              <p className="text-lg font-black text-foreground">
                {monetization.unpaidWatchHours.toFixed(2)} hrs
              </p>
            </div>
            <div className="p-3.5 rounded-2xl bg-secondary/40 border border-border/60">
              <p className="text-[11px] font-bold text-muted-foreground">Calculated Earnings</p>
              <p className="text-lg font-black text-primary">
                {monetization.recommendedBreakdown.totalRecommendedEtb.toFixed(2)} ETB
              </p>
            </div>
            <div className="p-3.5 rounded-2xl bg-secondary/40 border border-border/60">
              <p className="text-[11px] font-bold text-muted-foreground">Account Balance</p>
              <p className="text-lg font-black text-foreground">
                {(monetization.currentBalance ?? 0).toFixed(2)} ETB
              </p>
            </div>
            <div className="p-3.5 rounded-2xl bg-secondary/40 border border-border/60">
              <p className="text-[11px] font-bold text-muted-foreground">Total Withdrawn</p>
              <p className="text-lg font-black text-emerald-600">
                {monetization.totalPaidEtb.toFixed(2)} ETB
              </p>
            </div>
          </div>
        </div>
      )}

      {/* Videos Catalog Table */}
      <div className="space-y-4">
        <div className="flex items-center justify-between">
          <h2 className="text-lg font-black text-foreground flex items-center gap-2">
            <Video className="h-5 w-5 text-primary" />
            Uploaded Videos & Content Catalog
          </h2>
          <span className="text-xs font-bold text-muted-foreground">
            {videos.length} total videos
          </span>
        </div>

        <div className="rounded-3xl border border-border/70 bg-card overflow-hidden shadow-xs">
          {videos.length === 0 ? (
            <div className="p-16 text-center space-y-3">
              <Film className="h-10 w-10 text-muted-foreground mx-auto" />
              <h3 className="text-sm font-bold text-foreground">No videos uploaded yet</h3>
              <p className="text-xs text-muted-foreground">
                This creator studio has not uploaded any animations or educational content yet.
              </p>
            </div>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left border-collapse text-sm">
                <thead>
                  <tr className="border-b border-border/60 bg-muted/30 text-xs font-bold text-muted-foreground uppercase tracking-wider">
                    <th className="py-4 px-5">Video Title</th>
                    <th className="py-4 px-5">Age Rating</th>
                    <th className="py-4 px-5">Duration</th>
                    <th className="py-4 px-5">Views</th>
                    <th className="py-4 px-5">Status</th>
                    <th className="py-4 px-5">Uploaded Date</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border/50">
                  {videos.map((v: any) => (
                    <tr key={v.id} className="hover:bg-muted/30 transition">
                      <td className="py-4 px-5">
                        <div className="flex items-center gap-3">
                          {v.thumbnailUrl ? (
                            <img
                              src={v.thumbnailUrl}
                              alt={v.title}
                              className="h-10 w-16 object-cover rounded-xl border border-border/60 shrink-0 bg-secondary"
                            />
                          ) : (
                            <div className="h-10 w-16 bg-secondary flex items-center justify-center rounded-xl border border-border/60 text-muted-foreground shrink-0">
                              <Play className="h-4 w-4" />
                            </div>
                          )}
                          <div className="min-w-0">
                            <p className="font-extrabold text-xs text-foreground truncate max-w-sm">
                              {v.title}
                            </p>
                            <p className="text-[11px] text-muted-foreground truncate max-w-xs">
                              {v.description || "No description"}
                            </p>
                          </div>
                        </div>
                      </td>

                      <td className="py-4 px-5">
                        <Badge variant="outline" className="bg-secondary/60 text-xs font-semibold px-2 py-0.5 rounded-lg">
                          {v.ageBand || "ALL_AGES"}
                        </Badge>
                      </td>

                      <td className="py-4 px-5 text-xs text-muted-foreground font-mono">
                        {v.duration ? `${Math.floor(v.duration / 60)}m ${v.duration % 60}s` : "—"}
                      </td>

                      <td className="py-4 px-5 text-xs font-bold text-foreground">
                        {(v.viewsCount || 0).toLocaleString()}
                      </td>

                      <td className="py-4 px-5">
                        {v.status === "PUBLISHED" && (
                          <Badge className="bg-emerald-500/15 text-emerald-600 dark:text-emerald-400 border-emerald-500/30 text-xs font-semibold rounded-lg px-2.5 py-0.5">
                            Published
                          </Badge>
                        )}
                        {v.status === "PENDING_REVIEW" && (
                          <Badge className="bg-amber-500/15 text-amber-600 dark:text-amber-400 border-amber-500/30 text-xs font-semibold rounded-lg px-2.5 py-0.5">
                            In Review
                          </Badge>
                        )}
                        {v.status === "DRAFT" && (
                          <Badge variant="outline" className="text-muted-foreground text-xs font-semibold rounded-lg px-2.5 py-0.5">
                            Draft
                          </Badge>
                        )}
                        {v.status === "SUSPENDED" && (
                          <Badge className="bg-destructive/15 text-destructive border-destructive/30 text-xs font-semibold rounded-lg px-2.5 py-0.5">
                            Suspended
                          </Badge>
                        )}
                      </td>

                      <td className="py-4 px-5 text-xs text-muted-foreground">
                        {new Date(v.createdAt).toLocaleDateString("en-US", {
                          month: "short",
                          day: "numeric",
                          year: "numeric",
                        })}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>
      </div>

      {/* Edit Creator Studio Dialog */}
      <Dialog open={isEditOpen} onOpenChange={(open) => !open && setIsEditOpen(false)}>
        <DialogContent className="sm:max-w-[500px] rounded-3xl">
          <form onSubmit={handleSaveEdit}>
            <DialogHeader>
              <DialogTitle className="flex items-center gap-2">
                <Pencil className="h-5 w-5 text-primary" />
                Edit Creator Studio Details
              </DialogTitle>
              <DialogDescription>
                Update the studio channel name, description, payout preference, and verification status.
              </DialogDescription>
            </DialogHeader>

            <div className="space-y-4 py-4">
              <div className="space-y-1.5">
                <Label htmlFor="detail-studio-name" className="text-xs font-semibold">
                  Channel / Studio Name
                </Label>
                <Input
                  id="detail-studio-name"
                  value={editDisplayName}
                  onChange={(e) => setEditDisplayName(e.target.value)}
                  className="rounded-xl"
                  required
                />
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="detail-studio-bio" className="text-xs font-semibold">
                  Channel Description / Bio
                </Label>
                <textarea
                  id="detail-studio-bio"
                  rows={3}
                  value={editBio}
                  onChange={(e) => setEditBio(e.target.value)}
                  placeholder="Describe this creator's kids content and educational focus..."
                  className="w-full px-3 py-2 rounded-xl border border-input bg-background text-sm focus:outline-none focus:ring-2 focus:ring-primary/50"
                />
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="detail-payout-pref" className="text-xs font-semibold">
                    Payout Method
                  </Label>
                  <select
                    id="detail-payout-pref"
                    value={editPaymentPref}
                    onChange={(e) => setEditPaymentPref(e.target.value as any)}
                    className="w-full h-9 px-3 rounded-xl border border-input bg-background text-sm font-medium"
                  >
                    <option value="TELEBIRR">Telebirr</option>
                    <option value="CBE_BIRR">CBE</option>
                  </select>
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="detail-creator-status" className="text-xs font-semibold">
                    Verification Status
                  </Label>
                  <select
                    id="detail-creator-status"
                    value={editStatus}
                    onChange={(e) => setEditStatus(e.target.value)}
                    className="w-full h-9 px-3 rounded-xl border border-input bg-background text-sm font-medium"
                  >
                    <option value="PENDING_REVIEW">Pending Review</option>
                    <option value="APPROVED">Approved</option>
                    <option value="REJECTED">Rejected</option>
                    <option value="SUSPENDED">Suspended</option>
                  </select>
                </div>
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="detail-payout-account" className="text-xs font-semibold">
                    Account / CBE Number
                  </Label>
                  <Input
                    id="detail-payout-account"
                    value={editPaymentAccount}
                    onChange={(e) => setEditPaymentAccount(e.target.value)}
                    className="rounded-xl font-mono text-xs"
                  />
                </div>
                <div className="space-y-1.5">
                  <Label htmlFor="detail-payout-phone" className="text-xs font-semibold">
                    Payout Phone
                  </Label>
                  <Input
                    id="detail-payout-phone"
                    value={editPaymentPhone}
                    onChange={(e) => setEditPaymentPhone(e.target.value)}
                    className="rounded-xl font-mono text-xs"
                  />
                </div>
              </div>
            </div>

            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setIsEditOpen(false)}
                className="rounded-xl"
              >
                Cancel
              </Button>
              <Button
                type="submit"
                disabled={isSavingEdit}
                className="rounded-xl bg-primary text-primary-foreground font-bold"
              >
                {isSavingEdit && <Loader2 className="h-4 w-4 animate-spin mr-1.5" />}
                Save Changes
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </div>
  );
}
