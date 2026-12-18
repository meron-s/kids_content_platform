"use client";

import React, { useState } from "react";
import Link from "next/link";
import { AdminCreatorListItem, adminService } from "@/services/admin.service";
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
  CheckCircle2,
  XCircle,
  Users,
  Loader2,
  CreditCard,
  Building,
  Mail,
  Phone,
  Pencil,
  Eye,
  FileImage,
  ExternalLink,
} from "lucide-react";
import { toast } from "sonner";

interface Props {
  initialCreators: AdminCreatorListItem[];
  onRefresh: () => void;
}

export function CreatorManagementTable({ initialCreators, onRefresh }: Props) {
  const [creators, setCreators] = useState<AdminCreatorListItem[]>(initialCreators);
  const [processingId, setProcessingId] = useState<string | null>(null);
  const [inspectingKycCreator, setInspectingKycCreator] = useState<AdminCreatorListItem | null>(null);

  // Search & Filter State
  const [searchQuery, setSearchQuery] = useState("");
  const [statusFilter, setStatusFilter] = useState("ALL");

  // Edit Modal State
  const [editingCreator, setEditingCreator] = useState<AdminCreatorListItem | null>(null);
  const [editDisplayName, setEditDisplayName] = useState("");
  const [editBio, setEditBio] = useState("");
  const [editPaymentPref, setEditPaymentPref] = useState<"TELEBIRR" | "CBE_BIRR">("TELEBIRR");
  const [editPaymentAccount, setEditPaymentAccount] = useState("");
  const [editPaymentPhone, setEditPaymentPhone] = useState("");
  const [editStatus, setEditStatus] = useState("APPROVED");
  const [isSavingEdit, setIsSavingEdit] = useState(false);

  React.useEffect(() => {
    setCreators(initialCreators);
  }, [initialCreators]);

  const handleOpenEdit = (c: AdminCreatorListItem) => {
    setEditingCreator(c);
    setEditDisplayName(c.displayName || "");
    setEditBio(c.bio || "");
    const rawPref = (c.paymentPref || "TELEBIRR").toUpperCase();
    setEditPaymentPref(rawPref.includes("CBE") ? "CBE_BIRR" : "TELEBIRR");
    setEditPaymentAccount(c.paymentAccount || "");
    setEditPaymentPhone(c.paymentPhone || "");
    setEditStatus(c.status);
  };

  const handleSaveEdit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!editingCreator) return;

    setIsSavingEdit(true);
    try {
      await adminService.updateCreator(editingCreator.id, {
        displayName: editDisplayName.trim(),
        bio: editBio.trim(),
        paymentPref: editPaymentPref,
        paymentAccount: editPaymentAccount.trim() || undefined,
        paymentPhone: editPaymentPhone.trim() || undefined,
        status: editStatus as any,
      });
      toast.success(`Creator "${editDisplayName}" updated successfully`);
      setEditingCreator(null);
      onRefresh();
    } catch {
      toast.error("Failed to update creator profile");
    } finally {
      setIsSavingEdit(false);
    }
  };

  const handleApprove = async (creatorId: string, name: string) => {
    setProcessingId(creatorId);
    try {
      const updated = await adminService.approveCreator(creatorId);
      setCreators((prev) =>
        prev.map((c) => (c.id === creatorId ? { ...c, status: updated.status } : c)),
      );
      toast.success(`Creator "${name}" approved successfully`);
      onRefresh();
    } catch {
      toast.error("Failed to approve creator");
    } finally {
      setProcessingId(null);
    }
  };

  const handleReject = async (creatorId: string, name: string) => {
    const reason = window.prompt("Reason for rejecting creator studio:", "Incomplete studio identity documents");
    if (!reason) return;

    setProcessingId(creatorId);
    try {
      const updated = await adminService.rejectCreator(creatorId, reason);
      setCreators((prev) =>
        prev.map((c) => (c.id === creatorId ? { ...c, status: updated.status } : c)),
      );
      toast.info(`Creator "${name}" has been rejected`);
      onRefresh();
    } catch {
      toast.error("Failed to reject creator");
    } finally {
      setProcessingId(null);
    }
  };

  const filteredCreators = creators.filter((c) => {
    if (statusFilter !== "ALL" && c.status !== statusFilter) {
      return false;
    }
    const q = searchQuery.trim().toLowerCase();
    if (!q) return true;

    const searchableValues = [
      c.displayName,
      c.bio,
      c.user?.email,
      c.user?.phone,
      c.paymentPref,
      c.paymentAccount,
    ];

    return searchableValues.some((value) =>
      value ? value.toLowerCase().includes(q) : false,
    );
  });

  return (
    <div className="space-y-4">
      {/* Search and Filter Bar */}
      <div className="flex flex-col sm:flex-row gap-3 items-center justify-between">
        <div className="relative w-full sm:w-80">
          <SearchInput
            placeholder="Search creators by studio, email, phone..."
            value={searchQuery}
            onValueChange={setSearchQuery}
          />
        </div>

        <div className="flex items-center gap-1.5 overflow-x-auto w-full sm:w-auto p-1 bg-muted/40 rounded-2xl border border-border/50">
          {[
            { id: "ALL", label: "All Studios" },
            { id: "PENDING_REVIEW", label: "Pending" },
            { id: "APPROVED", label: "Approved" },
            { id: "REJECTED", label: "Rejected" },
          ].map((tab) => (
            <button
              key={tab.id}
              type="button"
              onClick={() => setStatusFilter(tab.id)}
              className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all ${
                statusFilter === tab.id
                  ? "bg-primary text-primary-foreground shadow-xs"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              {tab.label}
            </button>
          ))}
        </div>
      </div>

      {/* Main Table Card */}
      <div className="rounded-3xl border border-border/70 bg-card overflow-hidden shadow-xs">
        {filteredCreators.length === 0 ? (
          <div className="flex flex-col items-center justify-center p-16 text-center space-y-3">
            <div className="h-14 w-14 rounded-2xl bg-secondary flex items-center justify-center text-muted-foreground">
              <Users className="h-7 w-7" />
            </div>
            <h3 className="text-base font-bold text-foreground">
              {creators.length === 0 ? "No content creators found" : "No matching creators found"}
            </h3>
            <p className="text-xs text-muted-foreground max-w-sm">
              {creators.length === 0
                ? "Registered creators will appear here for studio identity and publishing authorization."
                : "Try adjusting your search query or status filter."}
            </p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left border-collapse text-sm">
              <thead>
                <tr className="border-b border-border/60 bg-muted/30 text-xs font-bold text-muted-foreground uppercase tracking-wider">
                  <th className="py-4 px-5">Creator / Studio</th>
                  <th className="py-4 px-5">Account & Contact</th>
                  <th className="py-4 px-5">Payout Preference</th>
                  <th className="py-4 px-5">Status</th>
                  <th className="py-4 px-5 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border/50">
                {filteredCreators.map((c) => (
                  <tr key={c.id} className="hover:bg-muted/30 transition">
                    <td className="py-4 px-5">
                      <div className="flex items-center gap-3">
                        <div className="h-10 w-10 rounded-2xl bg-primary/15 border border-primary/30 flex items-center justify-center font-bold text-primary shrink-0">
                          <Building className="h-5 w-5" />
                        </div>
                        <div className="min-w-0">
                          <p className="font-extrabold text-sm text-foreground">
                            {c.displayName}
                          </p>
                          <p className="text-xs text-muted-foreground truncate max-w-xs">
                            {c.bio || "No bio provided"}
                          </p>
                        </div>
                      </div>
                    </td>

                    <td className="py-4 px-5">
                      <div className="space-y-0.5 text-xs">
                        <p className="text-foreground font-medium flex items-center gap-1.5">
                          <Mail className="h-3.5 w-3.5 text-muted-foreground" />
                          {c.user?.email}
                        </p>
                        {c.user?.phone && (
                          <p className="text-muted-foreground flex items-center gap-1.5">
                            <Phone className="h-3.5 w-3.5 text-muted-foreground" />
                            {c.user.phone}
                          </p>
                        )}
                      </div>
                    </td>

                    <td className="py-4 px-5">
                      <Badge variant="outline" className="bg-secondary/70 border-border/70 text-xs font-semibold px-2.5 py-1 rounded-xl flex items-center gap-1.5 w-fit">
                        <img
                          src={c.paymentPref?.toUpperCase().includes("CBE") ? "/logos/cbe.jpeg" : "/logos/tele_birr.png"}
                          alt={c.paymentPref || "Telebirr"}
                          className="h-4 w-4 rounded object-contain"
                        />
                        {c.paymentPref?.toUpperCase().includes("CBE") ? "CBE" : "Telebirr"}
                      </Badge>
                    </td>

                    <td className="py-4 px-5">
                      <div className="flex flex-col gap-1">
                        {c.status === "PENDING_REVIEW" && (
                          <Badge className="bg-amber-500/15 text-amber-600 dark:text-amber-400 border-amber-500/30 text-xs font-semibold rounded-lg px-2.5 py-0.5 w-fit">
                            Pending Verification
                          </Badge>
                        )}
                        {c.status === "APPROVED" && (
                          <Badge className="bg-primary/20 text-[#2D5A07] dark:text-primary border-primary/40 text-xs font-semibold rounded-lg px-2.5 py-0.5 w-fit">
                            Approved Studio
                          </Badge>
                        )}
                        {c.status === "REJECTED" && (
                          <Badge className="bg-destructive/15 text-destructive border-destructive/30 text-xs font-semibold rounded-lg px-2.5 py-0.5 w-fit">
                            Rejected
                          </Badge>
                        )}
                        {c.documents && c.documents.length > 0 ? (
                          <div className="flex items-center gap-1.5 flex-wrap pt-0.5">
                            {c.documents.map((doc) => (
                              <button
                                key={doc.id}
                                type="button"
                                onClick={() => setInspectingKycCreator(c)}
                                className="group relative h-8 w-11 rounded-lg overflow-hidden border border-border/80 bg-secondary/40 hover:border-primary transition cursor-pointer shrink-0"
                                title={`Inspect ${doc.documentType.replace(/_/g, " ")} (${doc.status})`}
                              >
                                {doc.fileUrl.toLowerCase().includes(".pdf") ? (
                                  <div className="h-full w-full flex items-center justify-center text-[9px] font-black text-primary">
                                    PDF
                                  </div>
                                ) : (
                                  <img
                                    src={doc.fileUrl}
                                    alt={doc.documentType}
                                    className="h-full w-full object-cover group-hover:scale-105 transition"
                                  />
                                )}
                              </button>
                            ))}
                            <button
                              type="button"
                              onClick={() => setInspectingKycCreator(c)}
                              className="inline-flex items-center gap-1 text-[10px] font-bold text-primary hover:underline cursor-pointer"
                            >
                              <FileImage className="h-3 w-3" />
                              Inspect ({c.documents.length})
                            </button>
                          </div>
                        ) : (
                          <span className="text-[10px] font-bold text-muted-foreground">
                            No KYC document yet
                          </span>
                        )}
                      </div>
                    </td>

                    <td className="py-4 px-5 text-right">
                      <div className="flex items-center justify-end gap-2">
                        <Link
                          href={`/dashboard/creators/${c.id}`}
                          className="h-8 w-8 inline-flex items-center justify-center text-muted-foreground hover:text-primary hover:bg-primary/10 rounded-xl transition"
                          title="View Studio Details"
                        >
                          <Eye className="h-4 w-4" />
                        </Link>

                        <Button
                          size="sm"
                          variant="ghost"
                          onClick={() => handleOpenEdit(c)}
                          className="h-8 w-8 p-0 text-muted-foreground hover:text-primary hover:bg-primary/10 rounded-xl"
                          title="Edit Studio"
                        >
                          <Pencil className="h-4 w-4" />
                        </Button>

                        {c.status !== "APPROVED" && (
                          <Button
                            size="sm"
                            disabled={processingId === c.id}
                            onClick={() => handleApprove(c.id, c.displayName)}
                            className="bg-primary hover:bg-primary/90 text-primary-foreground text-xs font-bold rounded-xl h-8 px-3 cursor-pointer shadow-xs"
                          >
                            {processingId === c.id ? (
                              <Loader2 className="h-3.5 w-3.5 animate-spin" />
                            ) : (
                              <>
                                <CheckCircle2 className="h-3.5 w-3.5 mr-1" />
                                Approve
                              </>
                            )}
                          </Button>
                        )}

                        {c.status !== "REJECTED" && (
                          <Button
                            size="sm"
                            variant="outline"
                            disabled={processingId === c.id}
                            onClick={() => handleReject(c.id, c.displayName)}
                            className="border-destructive/30 text-destructive hover:bg-destructive/10 text-xs font-bold rounded-xl h-8 px-3 cursor-pointer"
                          >
                            <XCircle className="h-3.5 w-3.5 mr-1" />
                            Reject
                          </Button>
                        )}
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* Edit Creator Dialog */}
      <Dialog open={!!editingCreator} onOpenChange={(open) => !open && setEditingCreator(null)}>
        <DialogContent className="sm:max-w-[480px] rounded-3xl">
          <form onSubmit={handleSaveEdit}>
            <DialogHeader>
              <DialogTitle className="flex items-center gap-2">
                <Pencil className="h-5 w-5 text-primary" />
                Edit Creator Studio
              </DialogTitle>
              <DialogDescription>
                Update studio details, payout preferences, and account verification status.
              </DialogDescription>
            </DialogHeader>

            <div className="space-y-4 py-4">
              <div className="space-y-1.5">
                <Label htmlFor="studio-name" className="text-xs font-semibold">Studio / Channel Name</Label>
                <Input
                  id="studio-name"
                  value={editDisplayName}
                  onChange={(e) => setEditDisplayName(e.target.value)}
                  className="rounded-xl"
                  required
                />
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="studio-bio" className="text-xs font-semibold">Studio Bio</Label>
                <Input
                  id="studio-bio"
                  value={editBio}
                  onChange={(e) => setEditBio(e.target.value)}
                  className="rounded-xl"
                  placeholder="Animation, education, or storytelling focus"
                />
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="payout-pref" className="text-xs font-semibold">Payout Method</Label>
                  <select
                    id="payout-pref"
                    value={editPaymentPref}
                    onChange={(e) => setEditPaymentPref(e.target.value as any)}
                    className="w-full h-9 px-3 rounded-xl border border-input bg-background text-sm font-medium"
                  >
                    <option value="TELEBIRR">Telebirr</option>
                    <option value="CBE_BIRR">CBE</option>
                  </select>
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="creator-status" className="text-xs font-semibold">Verification Status</Label>
                  <select
                    id="creator-status"
                    value={editStatus}
                    onChange={(e) => setEditStatus(e.target.value)}
                    className="w-full h-9 px-3 rounded-xl border border-input bg-background text-sm font-medium"
                  >
                    <option value="PENDING_REVIEW">Pending Review</option>
                    <option value="APPROVED">Approved</option>
                    <option value="REJECTED">Rejected</option>
                  </select>
                </div>
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="payout-acc" className="text-xs font-semibold">Payout Account / Phone Number</Label>
                <Input
                  id="payout-acc"
                  value={editPaymentAccount || editPaymentPhone}
                  onChange={(e) => {
                    setEditPaymentAccount(e.target.value);
                    setEditPaymentPhone(e.target.value);
                  }}
                  className="rounded-xl font-mono text-xs"
                  placeholder="e.g. +251911234567 or 100012345678"
                />
              </div>
            </div>

            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setEditingCreator(null)}
                className="rounded-xl"
              >
                Cancel
              </Button>
              <Button
                type="submit"
                disabled={isSavingEdit}
                className="rounded-xl bg-primary text-primary-foreground font-bold hover:bg-primary/90"
              >
                {isSavingEdit ? <Loader2 className="h-4 w-4 animate-spin mr-1.5" /> : null}
                Save Changes
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      {/* KYC Documents Inspection & Approval Dialog */}
      <Dialog
        open={!!inspectingKycCreator}
        onOpenChange={(open) => !open && setInspectingKycCreator(null)}
      >
        <DialogContent className="sm:max-w-[680px] rounded-3xl max-h-[88vh] overflow-y-auto">
          {inspectingKycCreator && (
            <>
              <DialogHeader>
                <DialogTitle className="flex items-center gap-2">
                  <FileImage className="h-5 w-5 text-primary" />
                  KYC Verification Documents: {inspectingKycCreator.displayName}
                </DialogTitle>
                <DialogDescription>
                  Inspect submitted identity & tax documents before approving or rejecting studio verification.
                </DialogDescription>
              </DialogHeader>

              <div className="space-y-4 py-3">
                {!inspectingKycCreator.documents || inspectingKycCreator.documents.length === 0 ? (
                  <div className="p-8 rounded-2xl bg-secondary/40 text-center text-xs text-muted-foreground font-semibold">
                    No KYC documents uploaded by this studio yet.
                  </div>
                ) : (
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                    {inspectingKycCreator.documents.map((doc) => {
                      const isPdf = doc.fileUrl.toLowerCase().includes(".pdf");
                      return (
                        <div
                          key={doc.id}
                          className="rounded-2xl border border-border/80 bg-secondary/20 overflow-hidden flex flex-col"
                        >
                          {isPdf ? (
                            <a
                              href={doc.fileUrl}
                              target="_blank"
                              rel="noreferrer"
                              className="h-52 flex items-center justify-center text-xs font-bold text-primary hover:underline bg-muted/40"
                            >
                              Open PDF Document
                            </a>
                          ) : (
                            <a
                              href={doc.fileUrl}
                              target="_blank"
                              rel="noreferrer"
                              className="block bg-black/5"
                            >
                              <img
                                src={doc.fileUrl}
                                alt={doc.documentType}
                                className="w-full h-52 object-cover hover:opacity-90 transition"
                              />
                            </a>
                          )}
                          <div className="p-3 space-y-1.5 text-xs">
                            <div className="flex items-center justify-between gap-2">
                              <span className="font-extrabold text-foreground">
                                {doc.documentType.replace(/_/g, " ")}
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
                            <div className="flex items-center justify-between text-[11px] text-muted-foreground">
                              <span>{new Date(doc.createdAt).toLocaleString()}</span>
                              <a
                                href={doc.fileUrl}
                                target="_blank"
                                rel="noreferrer"
                                className="inline-flex items-center gap-1 font-bold text-primary hover:underline"
                              >
                                Full Size
                                <ExternalLink className="h-3 w-3" />
                              </a>
                            </div>
                          </div>
                        </div>
                      );
                    })}
                  </div>
                )}
              </div>

              <DialogFooter className="gap-2 sm:gap-2">
                <Button
                  type="button"
                  variant="outline"
                  onClick={() => setInspectingKycCreator(null)}
                  className="rounded-xl"
                >
                  Close
                </Button>
                {inspectingKycCreator.status !== "REJECTED" && (
                  <Button
                    type="button"
                    variant="outline"
                    disabled={processingId === inspectingKycCreator.id}
                    onClick={async () => {
                      const c = inspectingKycCreator;
                      await handleReject(c.id, c.displayName);
                      setInspectingKycCreator(null);
                    }}
                    className="border-destructive/30 text-destructive hover:bg-destructive/10 rounded-xl font-bold"
                  >
                    <XCircle className="h-4 w-4 mr-1.5" />
                    Reject Studio
                  </Button>
                )}
                {inspectingKycCreator.status !== "APPROVED" && (
                  <Button
                    type="button"
                    disabled={processingId === inspectingKycCreator.id}
                    onClick={async () => {
                      const c = inspectingKycCreator;
                      await handleApprove(c.id, c.displayName);
                      setInspectingKycCreator(null);
                    }}
                    className="rounded-xl bg-primary text-primary-foreground font-extrabold"
                  >
                    <CheckCircle2 className="h-4 w-4 mr-1.5" />
                    Approve & Verify Studio
                  </Button>
                )}
              </DialogFooter>
            </>
          )}
        </DialogContent>
      </Dialog>
    </div>
  );
}
