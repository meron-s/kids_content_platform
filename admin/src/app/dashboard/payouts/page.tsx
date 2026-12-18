"use client";

import React, { useEffect, useState, useCallback } from "react";
import Link from "next/link";
import {
  adminService,
  MonetizationSettings,
  CreatorMonetizationSummary,
  AdminPayoutRecord,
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
  Wallet,
  Settings2,
  Clock,
  Eye,
  Heart,
  CheckCircle2,
  AlertCircle,
  Loader2,
  RefreshCw,
  Send,
  History,
  TrendingUp,
  Sliders,
  XCircle,
  BellRing,
} from "lucide-react";
import { toast } from "sonner";

export default function AdminPayoutsPage() {
  const [settings, setSettings] = useState<MonetizationSettings | null>(null);
  const [creators, setCreators] = useState<CreatorMonetizationSummary[]>([]);
  const [payouts, setPayouts] = useState<AdminPayoutRecord[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [activeTab, setActiveTab] = useState<"REQUESTS" | "CREATORS" | "HISTORY">("CREATORS");
  const [searchQuery, setSearchQuery] = useState("");
  const [filterMode, setFilterMode] = useState<"ALL" | "MONETIZED" | "BELOW_THRESHOLD">("ALL");

  // Settings Modal state
  const [isSettingsOpen, setIsSettingsOpen] = useState(false);
  const [minWatchHours, setMinWatchHours] = useState("10");
  const [ratePerWatchHour, setRatePerWatchHour] = useState("20");
  const [ratePer1kViews, setRatePer1kViews] = useState("10");
  const [ratePerLike, setRatePerLike] = useState("0.5");
  const [bonusPerCompleted, setBonusPerCompleted] = useState("0.1");
  const [isSavingSettings, setIsSavingSettings] = useState(false);

  // Credit Earnings / Transfer Request Modal state
  const [payingCreator, setPayingCreator] = useState<CreatorMonetizationSummary | null>(null);
  const [disbursingRequest, setDisbursingRequest] = useState<AdminPayoutRecord | null>(null);
  const [payMethod, setPayMethod] = useState<"TELEBIRR" | "CBE_BIRR">("TELEBIRR");
  const [payAccount, setPayAccount] = useState("");
  const [payRef, setPayRef] = useState("");
  const [payNotes, setPayNotes] = useState("");
  const [isSubmittingPay, setIsSubmittingPay] = useState(false);
  const [processingRequestId, setProcessingRequestId] = useState<string | null>(null);

  const loadData = useCallback(async () => {
    setIsLoading(true);
    try {
      const [report, payoutsRes] = await Promise.all([
        adminService.getCreatorMonetizationReport(),
        adminService.getAllPayouts({ limit: 50 }),
      ]);
      if (report) {
        setSettings(report.settings);
        setCreators(report.creators || []);
        setMinWatchHours(String(report.settings.minWatchHours));
        setRatePerWatchHour(String(report.settings.ratePerWatchHourEtb));
        setRatePer1kViews(String(report.settings.ratePer1kViewsEtb));
        setRatePerLike(String(report.settings.ratePerLikeEtb));
        setBonusPerCompleted(String(report.settings.bonusPerCompletedViewEtb));
      }
      if (payoutsRes?.withdrawals) {
        setPayouts(payoutsRes.withdrawals);
      }
    } catch (err: any) {
      toast.error(err.message || "Failed to load creator monetization report");
    } finally {
      setIsLoading(false);
    }
  }, []);

  useEffect(() => {
    loadData();
  }, [loadData]);

  const handleSaveSettings = async (e: React.FormEvent) => {
    e.preventDefault();
    setIsSavingSettings(true);
    try {
      const updated = await adminService.updateMonetizationSettings({
        minWatchHours: Number(minWatchHours),
        ratePerWatchHourEtb: Number(ratePerWatchHour),
        ratePer1kViewsEtb: Number(ratePer1kViews),
        ratePerLikeEtb: Number(ratePerLike),
        bonusPerCompletedViewEtb: Number(bonusPerCompleted),
      });
      if (updated) {
        setSettings(updated);
        setMinWatchHours(String(updated.minWatchHours));
      }
      toast.success("Monetization threshold & payout formula updated");
      setIsSettingsOpen(false);
      await loadData();
    } catch (err: any) {
      toast.error(err.message || "Failed to update settings");
    } finally {
      setIsSavingSettings(false);
    }
  };

  const openPayModal = (creator: CreatorMonetizationSummary, requestRecord?: AdminPayoutRecord) => {
    setPayingCreator(creator);
    setDisbursingRequest(requestRecord || null);
    if (requestRecord) {
      const pref = (requestRecord.paymentMethod || "TELEBIRR").toUpperCase();
      setPayMethod(pref.includes("CBE") ? "CBE_BIRR" : "TELEBIRR");
      setPayAccount(requestRecord.paymentAccount || "");
      setPayRef("");
      setPayNotes(
        requestRecord.notes ||
          `Transferred ETB ${requestRecord.amount.toFixed(2)} via ${pref.includes("CBE") ? "CBE" : "Telebirr"}`
      );
    } else {
      const pref = (creator.paymentPref || "TELEBIRR").toUpperCase();
      setPayMethod(pref.includes("CBE") ? "CBE_BIRR" : "TELEBIRR");
      setPayAccount(creator.paymentAccount || creator.paymentPhone || creator.phone || "");
      setPayRef("");
      setPayNotes(
        `Monthly video earnings (${creator.unpaidWatchHours.toFixed(2)}h above ${creator.minWatchHoursRequired}h goal, ${creator.unpaidViews} views)`
      );
    }
  };

  const handleConfirmPay = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!payingCreator) return;

    setIsSubmittingPay(true);
    try {
      if (disbursingRequest) {
        await adminService.disbursePayout(disbursingRequest.id, {
          transactionRef: payRef.trim() || undefined,
          notes: payNotes.trim() || undefined,
        });
        toast.success(
          `Marked ${disbursingRequest.amount.toFixed(2)} ETB transferred to ${payingCreator.displayName}`
        );
      } else {
        const expectedAmount = payingCreator.recommendedBreakdown.totalRecommendedEtb;
        if (!payingCreator.isMonetized || expectedAmount <= 0) {
          toast.error("Only monetized creators with calculated uncredited metrics can be credited");
          setIsSubmittingPay(false);
          return;
        }
        await adminService.creditCreatorEarnings({
          creatorId: payingCreator.creatorId,
          notes: payNotes.trim() || undefined,
        });
        toast.success(
          `Credited ${expectedAmount.toFixed(2)} ETB to ${payingCreator.displayName}'s account balance`
        );
      }
      setPayingCreator(null);
      setDisbursingRequest(null);
      loadData();
    } catch (err: any) {
      toast.error(err.message || "Failed to process creator transaction");
    } finally {
      setIsSubmittingPay(false);
    }
  };

  const handleApproveRequest = async (req: AdminPayoutRecord) => {
    setProcessingRequestId(req.id);
    try {
      await adminService.approvePayout(req.id);
      toast.success(`Approved payout request from ${req.creatorName}`);
      loadData();
    } catch (err: any) {
      toast.error(err.message || "Failed to approve payout request");
    } finally {
      setProcessingRequestId(null);
    }
  };

  const handleRejectRequest = async (req: AdminPayoutRecord) => {
    const reason = window.prompt(
      `Rejection reason for ${req.creatorName}:`,
      "Metrics verification pending or incomplete payout details"
    );
    if (!reason) return;
    setProcessingRequestId(req.id);
    try {
      await adminService.rejectPayout(req.id, reason);
      toast.info(`Rejected payout request from ${req.creatorName}`);
      loadData();
    } catch (err: any) {
      toast.error(err.message || "Failed to reject payout request");
    } finally {
      setProcessingRequestId(null);
    }
  };

  const pendingRequests = payouts.filter((p) => p.status === "PENDING" || p.status === "APPROVED");

  const filteredCreators = creators.filter((c) => {
    if (filterMode === "MONETIZED" && !c.isMonetized) return false;
    if (filterMode === "BELOW_THRESHOLD" && c.isMonetized) return false;
    if (searchQuery.trim()) {
      const q = searchQuery.trim().toLowerCase();
      return [c.displayName, c.email, c.phone].some((value) =>
        value ? value.toLowerCase().includes(q) : false,
      );
    }
    return true;
  });

  const monetizedCount = creators.filter((c) => c.isMonetized).length;
  const totalUnpaidHours = creators.reduce((sum, c) => sum + c.unpaidWatchHours, 0);
  const totalDisbursedEtb = creators.reduce((sum, c) => sum + c.totalPaidEtb, 0);
  const totalRecommendedEtb = creators.reduce(
    (sum, c) => sum + (c.isMonetized ? c.recommendedBreakdown.totalRecommendedEtb : 0),
    0
  );

  return (
    <div className="space-y-6 font-sans">
      {/* Header Banner */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 bg-card/60 backdrop-blur-md p-6 rounded-3xl border border-border/80 shadow-xs">
        <div className="space-y-1">
          <div className="flex items-center gap-2.5">
            <h1 className="text-2xl font-black tracking-tight text-foreground">
              Creator Monetization & Payouts
            </h1>
            <Badge className="bg-primary/20 text-primary-foreground dark:text-primary border border-primary/40 text-[11px] font-extrabold rounded-full">
              Admin Calculated
            </Badge>
          </div>
          <p className="text-xs text-muted-foreground max-w-2xl">
            Watch hours count from 0 once a verified creator crosses the minimum threshold. Calculate monthly video earnings to credit their account balance, and transfer payouts when they request withdrawals.
          </p>
        </div>

        <div className="flex items-center gap-2">
          <Button
            size="sm"
            variant="outline"
            onClick={() => setIsSettingsOpen(true)}
            className="rounded-2xl h-10 px-4 text-xs font-bold cursor-pointer"
          >
            <Sliders className="h-3.5 w-3.5 mr-2 text-primary" />
            Threshold & Rates
          </Button>

          <Button
            size="sm"
            variant="outline"
            onClick={loadData}
            disabled={isLoading}
            className="rounded-2xl h-10 px-4 text-xs font-bold cursor-pointer"
          >
            <RefreshCw className={`h-3.5 w-3.5 mr-2 text-primary ${isLoading ? "animate-spin" : ""}`} />
            Refresh
          </Button>
        </div>
      </div>

      {/* KPI Summary Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <div className="bg-card/70 p-5 rounded-3xl border border-border/70 shadow-xs space-y-2">
          <div className="flex items-center justify-between text-xs font-bold text-muted-foreground">
            <span>Min Watch Threshold</span>
            <Clock className="h-4 w-4 text-primary" />
          </div>
          <p className="text-2xl font-black text-foreground">
            {settings?.minWatchHours ?? 10} hrs
          </p>
          <p className="text-[11px] text-muted-foreground">
            {monetizedCount} of {creators.length} creators eligible
          </p>
        </div>

        <div className="bg-card/70 p-5 rounded-3xl border border-border/70 shadow-xs space-y-2">
          <div className="flex items-center justify-between text-xs font-bold text-muted-foreground">
            <span>Uncredited Hours (Above Goal)</span>
            <TrendingUp className="h-4 w-4 text-primary" />
          </div>
          <p className="text-2xl font-black text-foreground">
            {totalUnpaidHours.toFixed(2)} hrs
          </p>
          <p className="text-[11px] text-muted-foreground">
            Counted from 0 above {settings?.minWatchHours ?? 4}h threshold
          </p>
        </div>

        <div className="bg-card/70 p-5 rounded-3xl border border-border/70 shadow-xs space-y-2">
          <div className="flex items-center justify-between text-xs font-bold text-muted-foreground">
            <span>Monthly Earnings Pool</span>
            <Settings2 className="h-4 w-4 text-amber-500" />
          </div>
          <p className="text-2xl font-black text-foreground">
            {totalRecommendedEtb.toFixed(2)} ETB
          </p>
          <p className="text-[11px] text-muted-foreground">
            Ready to credit to creator balances
          </p>
        </div>

        <div className="bg-card/70 p-5 rounded-3xl border border-border/70 shadow-xs space-y-2">
          <div className="flex items-center justify-between text-xs font-bold text-muted-foreground">
            <span>Total Paid Out</span>
            <Wallet className="h-4 w-4 text-emerald-500" />
          </div>
          <p className="text-2xl font-black text-foreground">
            {totalDisbursedEtb.toFixed(2)} ETB
          </p>
          <p className="text-[11px] text-muted-foreground">
            {payouts.filter((p) => p.status === "DISBURSED").length} completed disbursements
          </p>
        </div>
      </div>

      {/* Active Rate Formula Pill Bar */}
      {settings && (
        <div className="flex flex-wrap items-center justify-between gap-3 px-5 py-3 rounded-2xl bg-secondary/40 border border-border/60 text-xs">
          <div className="flex flex-wrap items-center gap-3">
            <span className="font-black text-foreground">Active Calculation Weights:</span>
            <Badge variant="outline" className="font-bold">
              {settings.ratePerWatchHourEtb} ETB / Watch Hour
            </Badge>
            <Badge variant="outline" className="font-bold">
              {settings.ratePer1kViewsEtb} ETB / 1K Views
            </Badge>
            <Badge variant="outline" className="font-bold">
              {settings.ratePerLikeEtb} ETB / Favorite
            </Badge>
            <Badge variant="outline" className="font-bold">
              {settings.bonusPerCompletedViewEtb} ETB / Completed Play
            </Badge>
          </div>
          <button
            type="button"
            onClick={() => setIsSettingsOpen(true)}
            className="text-primary font-bold hover:underline cursor-pointer"
          >
            Adjust Rates
          </button>
        </div>
      )}

      {/* Main Tabs & Filter Row */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
        <div className="flex items-center gap-2 p-1 bg-muted/40 rounded-2xl border border-border/50 w-fit flex-wrap">
          <button
            type="button"
            onClick={() => setActiveTab("REQUESTS")}
            className={`px-4 py-2 rounded-xl text-xs font-bold transition flex items-center gap-1.5 cursor-pointer ${
              activeTab === "REQUESTS"
                ? "bg-primary text-primary-foreground shadow-xs"
                : "text-muted-foreground hover:text-foreground"
            }`}
          >
            <BellRing className="h-3.5 w-3.5" />
            Payout Requests ({pendingRequests.length})
          </button>
          <button
            type="button"
            onClick={() => setActiveTab("CREATORS")}
            className={`px-4 py-2 rounded-xl text-xs font-bold transition flex items-center gap-1.5 cursor-pointer ${
              activeTab === "CREATORS"
                ? "bg-primary text-primary-foreground shadow-xs"
                : "text-muted-foreground hover:text-foreground"
            }`}
          >
            <Wallet className="h-3.5 w-3.5" />
            Monthly Earnings &amp; Balances
          </button>
          <button
            type="button"
            onClick={() => setActiveTab("HISTORY")}
            className={`px-4 py-2 rounded-xl text-xs font-bold transition flex items-center gap-1.5 cursor-pointer ${
              activeTab === "HISTORY"
                ? "bg-primary text-primary-foreground shadow-xs"
                : "text-muted-foreground hover:text-foreground"
            }`}
          >
            <History className="h-3.5 w-3.5" />
            Payment History ({payouts.length})
          </button>
        </div>

        {activeTab === "CREATORS" && (
          <div className="flex flex-col sm:flex-row items-center gap-2">
            <div className="relative w-full sm:w-64">
              <SearchInput
                placeholder="Search studio, email..."
                value={searchQuery}
                onValueChange={setSearchQuery}
                containerClassName="w-full sm:w-64"
                className="pl-9 h-9 rounded-xl text-xs"
              />
            </div>

            <div className="flex items-center gap-1 p-1 bg-muted/40 rounded-xl border border-border/50">
              {[
                { id: "ALL", label: "All" },
                { id: "MONETIZED", label: "Monetized" },
                { id: "BELOW_THRESHOLD", label: "Below Goal" },
              ].map((t) => (
                <button
                  key={t.id}
                  type="button"
                  onClick={() => setFilterMode(t.id as any)}
                  className={`px-2.5 py-1 rounded-lg text-[11px] font-bold cursor-pointer ${
                    filterMode === t.id
                      ? "bg-[#04253A] text-primary dark:bg-primary dark:text-primary-foreground"
                      : "text-muted-foreground hover:text-foreground"
                  }`}
                >
                  {t.label}
                </button>
              ))}
            </div>
          </div>
        )}
      </div>

      {/* Main Content */}
      {isLoading ? (
        <div className="p-16 text-center space-y-3 rounded-3xl border border-border/70 bg-card">
          <Loader2 className="h-8 w-8 animate-spin text-primary mx-auto" />
          <p className="text-xs text-muted-foreground font-semibold">
            Calculating watch metrics & payouts...
          </p>
        </div>
      ) : activeTab === "REQUESTS" ? (
        <div className="rounded-3xl border border-border/70 bg-card overflow-hidden shadow-xs">
          {pendingRequests.length === 0 ? (
            <div className="p-16 text-center space-y-2">
              <CheckCircle2 className="h-10 w-10 text-emerald-500 mx-auto" />
              <p className="text-sm font-bold text-foreground">No pending creator payout requests</p>
              <p className="text-xs text-muted-foreground">
                When verified creators ask for payout from their app, their requests appear here for approval or rejection.
              </p>
            </div>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left border-collapse text-sm">
                <thead>
                  <tr className="border-b border-border/60 bg-muted/30 text-[11px] font-bold text-muted-foreground uppercase tracking-wider">
                    <th className="py-4 px-5">Creator Studio</th>
                    <th className="py-4 px-5">Payout Method</th>
                    <th className="py-4 px-5">Request Notes</th>
                    <th className="py-4 px-5">Requested Amount</th>
                    <th className="py-4 px-5">Status</th>
                    <th className="py-4 px-5 text-right">Actions</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border/50">
                  {pendingRequests.map((req) => {
                    const creatorSummary = creators.find((c) => c.creatorId === req.creatorId);
                    const isCbe = req.paymentMethod.toUpperCase().includes("CBE");
                    return (
                      <tr key={req.id} className="hover:bg-muted/30 transition">
                        <td className="py-4 px-5">
                          <Link
                            href={`/dashboard/creators/${req.creatorId}`}
                            className="font-extrabold text-sm text-foreground hover:text-primary"
                          >
                            {req.creatorName}
                          </Link>
                          <p className="text-[11px] text-muted-foreground">
                            {new Date(req.createdAt).toLocaleString()}
                          </p>
                        </td>
                        <td className="py-4 px-5 text-xs">
                          <div className="flex items-center gap-2 font-bold text-foreground">
                            <img
                              src={isCbe ? "/logos/cbe.jpeg" : "/logos/tele_birr.png"}
                              alt={isCbe ? "CBE" : "Telebirr"}
                              className="h-5 w-5 rounded object-contain"
                            />
                            <span>{isCbe ? "CBE" : "Telebirr"}</span>
                          </div>
                          <p className="font-mono text-muted-foreground mt-0.5">
                            {req.paymentAccount}
                          </p>
                        </td>
                        <td className="py-4 px-5 text-xs text-muted-foreground max-w-xs">
                          {req.metricsSnapshot && typeof req.metricsSnapshot.availableBalanceBeforeRequest === "number" ? (
                            <p className="font-semibold text-foreground">
                              Balance before request: {Number(req.metricsSnapshot.availableBalanceBeforeRequest).toFixed(2)} ETB
                            </p>
                          ) : null}
                          {req.notes && <p className="truncate">{req.notes}</p>}
                        </td>
                        <td className="py-4 px-5 font-black text-primary text-sm">
                          {req.amount.toFixed(2)} ETB
                        </td>
                        <td className="py-4 px-5">
                          <Badge className="bg-amber-500/15 text-amber-600 border-amber-500/30 text-[11px] font-bold">
                            {req.status}
                          </Badge>
                        </td>
                        <td className="py-4 px-5 text-right">
                          <div className="inline-flex items-center gap-1.5">
                            {req.status === "PENDING" && (
                              <Button
                                size="sm"
                                variant="outline"
                                disabled={processingRequestId === req.id}
                                onClick={() => handleApproveRequest(req)}
                                className="rounded-xl h-8 px-2.5 text-xs font-bold cursor-pointer"
                              >
                                Approve
                              </Button>
                            )}
                            <Button
                              size="sm"
                              disabled={processingRequestId === req.id}
                              onClick={() =>
                                openPayModal(
                                  creatorSummary ?? {
                                    creatorId: req.creatorId,
                                    displayName: req.creatorName,
                                    status: "APPROVED",
                                    totalVideos: 0,
                                    publishedVideos: 0,
                                    totalViews: 0,
                                    completedViews: 0,
                                    totalLikes: 0,
                                    totalWatchSec: 0,
                                    totalWatchMinutes: 0,
                                    totalWatchHours: 0,
                                    watchHoursAboveThreshold: 0,
                                    paidWatchSec: 0,
                                    paidWatchHours: 0,
                                    paidViews: 0,
                                    paidLikes: 0,
                                    paidCompletedViews: 0,
                                    unpaidWatchHours: 0,
                                    unpaidViews: 0,
                                    unpaidLikes: 0,
                                    unpaidCompletedViews: 0,
                                    minWatchHoursRequired: settings?.minWatchHours ?? 4,
                                    isKycVerified: true,
                                    meetsWatchHours: true,
                                    isMonetized: true,
                                    watchHoursProgressPercent: 100,
                                    currentBalance: 0,
                                    totalEarnedEtb: 0,
                                    totalPaidEtb: 0,
                                    pendingPayoutsEtb: req.amount,
                                    payoutsCount: 0,
                                    recommendedBreakdown: {
                                      watchHoursAmountEtb: 0,
                                      viewsAmountEtb: 0,
                                      likesAmountEtb: 0,
                                      completedBonusEtb: 0,
                                      totalRecommendedEtb: 0,
                                    },
                                  },
                                  req
                                )
                              }
                              className="bg-primary text-primary-foreground rounded-xl h-8 px-3 text-xs font-extrabold cursor-pointer"
                            >
                              <Send className="h-3 w-3 mr-1" />
                              Mark Transferred
                            </Button>
                            <Button
                              size="sm"
                              variant="outline"
                              disabled={processingRequestId === req.id}
                              onClick={() => handleRejectRequest(req)}
                              className="border-destructive/30 text-destructive hover:bg-destructive/10 rounded-xl h-8 px-2.5 text-xs font-bold cursor-pointer"
                            >
                              <XCircle className="h-3 w-3 mr-1" />
                              Reject
                            </Button>
                          </div>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
          )}
        </div>
      ) : activeTab === "CREATORS" ? (
        <div className="rounded-3xl border border-border/70 bg-card overflow-hidden shadow-xs">
          {filteredCreators.length === 0 ? (
            <div className="p-16 text-center space-y-2">
              <AlertCircle className="h-10 w-10 text-muted-foreground mx-auto" />
              <p className="text-sm font-bold text-foreground">No creators match filter</p>
            </div>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left border-collapse text-sm">
                <thead>
                  <tr className="border-b border-border/60 bg-muted/30 text-[11px] font-bold text-muted-foreground uppercase tracking-wider">
                    <th className="py-4 px-5">Creator Studio</th>
                    <th className="py-4 px-5">Watch Hours Goal</th>
                    <th className="py-4 px-5">Uncredited Metrics (Above Goal)</th>
                    <th className="py-4 px-5">Calculated Monthly</th>
                    <th className="py-4 px-5">Balance & Withdrawn</th>
                    <th className="py-4 px-5 text-right">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border/50">
                  {filteredCreators.map((c) => {
                    const calculatedEtb = c.recommendedBreakdown.totalRecommendedEtb;
                    const canCredit = c.isMonetized && calculatedEtb > 0;
                    return (
                      <tr key={c.creatorId} className="hover:bg-muted/30 transition">
                        <td className="py-4 px-5">
                          <div className="space-y-1">
                            <Link
                              href={`/dashboard/creators/${c.creatorId}`}
                              className="font-extrabold text-sm text-foreground hover:text-primary transition"
                            >
                              {c.displayName}
                            </Link>
                            <div className="flex items-center gap-1.5 flex-wrap">
                              {c.isMonetized ? (
                                <Badge className="bg-emerald-500/15 text-emerald-600 dark:text-emerald-400 border-emerald-500/30 text-[10px] font-bold">
                                  <CheckCircle2 className="h-3 w-3 mr-1" />
                                  Monetized
                                </Badge>
                              ) : (
                                <Badge className="bg-amber-500/15 text-amber-600 dark:text-amber-400 border-amber-500/30 text-[10px] font-bold">
                                  {!c.isKycVerified ? "KYC Pending" : "Below Min Hours"}
                                </Badge>
                              )}
                              <span className="text-[11px] text-muted-foreground">
                                {c.paymentPref || "TELEBIRR"} • {c.paymentAccount || c.paymentPhone || "No Acc"}
                              </span>
                            </div>
                          </div>
                        </td>

                        <td className="py-4 px-5 min-w-[180px]">
                          <div className="space-y-1.5">
                            <div className="flex items-center justify-between text-xs font-bold">
                              <span>{c.totalWatchHours.toFixed(2)} hrs</span>
                              <span className="text-muted-foreground">
                                / {c.minWatchHoursRequired}h ({c.watchHoursProgressPercent}%)
                              </span>
                            </div>
                            <div className="h-2 rounded-full bg-secondary overflow-hidden">
                              <div
                                className={`h-full rounded-full ${
                                  c.meetsWatchHours ? "bg-emerald-500" : "bg-primary"
                                }`}
                                style={{ width: `${c.watchHoursProgressPercent}%` }}
                              />
                            </div>
                            <p className="text-[10px] text-muted-foreground font-semibold">
                              Above threshold (from 0): {c.watchHoursAboveThreshold.toFixed(2)}h
                            </p>
                          </div>
                        </td>

                        <td className="py-4 px-5">
                          <div className="flex flex-wrap gap-2 text-xs">
                            <span className="inline-flex items-center gap-1 font-semibold bg-secondary/50 px-2 py-0.5 rounded-lg">
                              <Clock className="h-3 w-3 text-primary" />
                              {c.unpaidWatchHours.toFixed(2)}h
                            </span>
                            <span className="inline-flex items-center gap-1 font-semibold bg-secondary/50 px-2 py-0.5 rounded-lg">
                              <Eye className="h-3 w-3 text-sky-500" />
                              {c.unpaidViews}
                            </span>
                            <span className="inline-flex items-center gap-1 font-semibold bg-secondary/50 px-2 py-0.5 rounded-lg">
                              <Heart className="h-3 w-3 text-rose-500" />
                              {c.unpaidLikes}
                            </span>
                          </div>
                        </td>

                        <td className="py-4 px-5">
                          <div>
                            <p className="font-black text-sm text-foreground">
                              {calculatedEtb.toFixed(2)} ETB
                            </p>
                            <p className="text-[10px] text-muted-foreground">
                              Hrs {c.recommendedBreakdown.watchHoursAmountEtb.toFixed(1)} + Views {c.recommendedBreakdown.viewsAmountEtb.toFixed(1)} + Likes {c.recommendedBreakdown.likesAmountEtb.toFixed(1)}
                            </p>
                          </div>
                        </td>

                        <td className="py-4 px-5">
                          <p className="font-black text-sm text-emerald-600 dark:text-emerald-400">
                            {(c.currentBalance ?? 0).toFixed(2)} ETB
                          </p>
                          <p className="text-[10px] text-muted-foreground">
                            Withdrawn: {c.totalPaidEtb.toFixed(2)} ETB ({c.payoutsCount})
                          </p>
                        </td>

                        <td className="py-4 px-5 text-right">
                          {canCredit ? (
                            <Button
                              size="sm"
                              onClick={() => openPayModal(c)}
                              className="bg-primary hover:bg-primary/90 text-primary-foreground font-extrabold text-xs rounded-xl h-8 px-3.5 cursor-pointer shadow-xs"
                            >
                              <Wallet className="h-3.5 w-3.5 mr-1.5" />
                              Credit {calculatedEtb.toFixed(2)} ETB
                            </Button>
                          ) : !c.isKycVerified ? (
                            <Badge
                              variant="outline"
                              className="text-[11px] font-bold text-amber-600 border-amber-500/30 bg-amber-500/10"
                            >
                              Awaiting KYC
                            </Badge>
                          ) : !c.meetsWatchHours ? (
                            <Badge
                              variant="outline"
                              className="text-[11px] font-bold text-muted-foreground border-border bg-muted/40"
                            >
                              Below {c.minWatchHoursRequired}h Goal
                            </Badge>
                          ) : (
                            <Badge
                              variant="outline"
                              className="text-[11px] font-bold text-emerald-600 dark:text-emerald-400 border-emerald-500/30 bg-emerald-500/10"
                            >
                              <CheckCircle2 className="h-3 w-3 mr-1" />
                              All Credited
                            </Badge>
                          )}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
          )}
        </div>
      ) : (
        <div className="rounded-3xl border border-border/70 bg-card overflow-hidden shadow-xs">
          {payouts.length === 0 ? (
            <div className="p-16 text-center space-y-2">
              <History className="h-10 w-10 text-muted-foreground mx-auto" />
              <p className="text-sm font-bold text-foreground">No payouts processed yet</p>
            </div>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left border-collapse text-sm">
                <thead>
                  <tr className="border-b border-border/60 bg-muted/30 text-[11px] font-bold text-muted-foreground uppercase tracking-wider">
                    <th className="py-4 px-5">Creator</th>
                    <th className="py-4 px-5">Amount Paid</th>
                    <th className="py-4 px-5">Destination</th>
                    <th className="py-4 px-5">Request Note</th>
                    <th className="py-4 px-5">Status</th>
                    <th className="py-4 px-5">Reference / Date</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border/50">
                  {payouts.map((p) => (
                    <tr key={p.id} className="hover:bg-muted/30 transition">
                      <td className="py-4 px-5 font-bold text-foreground">
                        {p.creatorName}
                      </td>
                      <td className="py-4 px-5 font-black text-foreground">
                        {p.amount.toFixed(2)} {p.currency}
                      </td>
                      <td className="py-4 px-5 text-xs">
                        <Badge variant="outline" className="mr-1.5 font-bold inline-flex items-center gap-1.5">
                          <img
                            src={p.paymentMethod.toUpperCase().includes("CBE") ? "/logos/cbe.jpeg" : "/logos/tele_birr.png"}
                            alt={p.paymentMethod}
                            className="h-3.5 w-3.5 rounded object-contain"
                          />
                          {p.paymentMethod.toUpperCase().includes("CBE") ? "CBE" : "Telebirr"}
                        </Badge>
                        <span className="font-mono text-muted-foreground">
                          {p.paymentAccount}
                        </span>
                      </td>
                      <td className="py-4 px-5 text-xs text-muted-foreground">
                        {p.notes || "Creator balance payout request"}
                      </td>
                      <td className="py-4 px-5">
                        <Badge
                          className={
                            p.status === "DISBURSED"
                              ? "bg-emerald-500/15 text-emerald-600 border-emerald-500/30"
                              : p.status === "REJECTED"
                              ? "bg-destructive/15 text-destructive border-destructive/30"
                              : "bg-amber-500/15 text-amber-600 border-amber-500/30"
                          }
                        >
                          {p.status}
                        </Badge>
                      </td>
                      <td className="py-4 px-5 text-xs text-muted-foreground">
                        <p className="font-mono">{p.transactionRef || "—"}</p>
                        <p>{new Date(p.disbursedAt || p.createdAt).toLocaleString()}</p>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>
      )}

      {/* Monetization Threshold & Formula Config Dialog */}
      <Dialog open={isSettingsOpen} onOpenChange={setIsSettingsOpen}>
        <DialogContent className="sm:max-w-[480px] rounded-3xl">
          <form onSubmit={handleSaveSettings}>
            <DialogHeader>
              <DialogTitle className="flex items-center gap-2">
                <Sliders className="h-5 w-5 text-primary" />
                Monetization Threshold & Rate Calculator
              </DialogTitle>
              <DialogDescription>
                Configure minimum watch hours required for creator monetization and metric weights used for Admin payout calculations.
              </DialogDescription>
            </DialogHeader>

            <div className="space-y-4 py-4">
              <div className="space-y-1.5">
                <Label className="text-xs font-bold">
                  Minimum Watch Hours to Unlock Monetization (hrs)
                </Label>
                <Input
                  type="number"
                  step="0.5"
                  min="0"
                  value={minWatchHours}
                  onChange={(e) => setMinWatchHours(e.target.value)}
                  className="rounded-xl"
                  required
                />
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label className="text-xs font-bold">Rate per Watch Hour (ETB)</Label>
                  <Input
                    type="number"
                    step="0.01"
                    min="0"
                    value={ratePerWatchHour}
                    onChange={(e) => setRatePerWatchHour(e.target.value)}
                    className="rounded-xl"
                    required
                  />
                </div>
                <div className="space-y-1.5">
                  <Label className="text-xs font-bold">Rate per 1,000 Views (ETB)</Label>
                  <Input
                    type="number"
                    step="0.01"
                    min="0"
                    value={ratePer1kViews}
                    onChange={(e) => setRatePer1kViews(e.target.value)}
                    className="rounded-xl"
                    required
                  />
                </div>
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label className="text-xs font-bold">Rate per Like / Favorite (ETB)</Label>
                  <Input
                    type="number"
                    step="0.01"
                    min="0"
                    value={ratePerLike}
                    onChange={(e) => setRatePerLike(e.target.value)}
                    className="rounded-xl"
                    required
                  />
                </div>
                <div className="space-y-1.5">
                  <Label className="text-xs font-bold">Bonus per Completed Play (ETB)</Label>
                  <Input
                    type="number"
                    step="0.01"
                    min="0"
                    value={bonusPerCompleted}
                    onChange={(e) => setBonusPerCompleted(e.target.value)}
                    className="rounded-xl"
                    required
                  />
                </div>
              </div>
            </div>

            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setIsSettingsOpen(false)}
                className="rounded-xl"
              >
                Cancel
              </Button>
              <Button
                type="submit"
                disabled={isSavingSettings}
                className="rounded-xl bg-primary text-primary-foreground font-bold"
              >
                {isSavingSettings && <Loader2 className="h-4 w-4 animate-spin mr-1.5" />}
                Save Settings
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      {/* Pay Creator Calculation & Confirmation Modal */}
      <Dialog open={!!payingCreator} onOpenChange={(open) => !open && setPayingCreator(null)}>
        <DialogContent className="sm:max-w-[520px] rounded-3xl">
          {payingCreator && (
            <form onSubmit={handleConfirmPay}>
              <DialogHeader>
                <DialogTitle className="flex items-center gap-2">
                  {disbursingRequest ? (
                    <Send className="h-5 w-5 text-primary" />
                  ) : (
                    <Wallet className="h-5 w-5 text-primary" />
                  )}
                  {disbursingRequest
                    ? `Transfer Payout: ${payingCreator.displayName}`
                    : `Credit Monthly Earnings: ${payingCreator.displayName}`}
                </DialogTitle>
                <DialogDescription>
                  {disbursingRequest
                    ? "Transfer the requested payout to the creator's Telebirr/CBE account and record the reference. Their account balance was debited on request."
                    : "Calculate monthly video earnings from watch hours above the threshold (counted from 0) and credit the amount to the creator's account balance."}
                </DialogDescription>
              </DialogHeader>

              {disbursingRequest ? (
                <div className="space-y-4 py-4">
                  <div className="p-4 rounded-2xl bg-secondary/50 border border-border/60 space-y-2 text-xs">
                    <div className="flex justify-between items-center">
                      <span className="text-muted-foreground font-semibold">Requested Payout Amount</span>
                      <span className="text-base font-black text-primary">
                        {disbursingRequest.amount.toFixed(2)} ETB
                      </span>
                    </div>
                    <div className="flex justify-between items-center">
                      <span className="text-muted-foreground font-semibold">Destination</span>
                      <span className="font-bold">
                        {payMethod === "CBE_BIRR" ? "CBE" : "Telebirr"} • {payAccount}
                      </span>
                    </div>
                  </div>

                  <div className="space-y-1.5">
                    <Label className="text-xs font-bold">Bank / Telebirr Transfer Reference (Optional)</Label>
                    <Input
                      value={payRef}
                      onChange={(e) => setPayRef(e.target.value)}
                      placeholder="Auto-generated if empty"
                      className="rounded-xl font-mono text-xs"
                    />
                  </div>

                  <div className="space-y-1.5">
                    <Label className="text-xs font-bold">Transfer Note</Label>
                    <Input
                      value={payNotes}
                      onChange={(e) => setPayNotes(e.target.value)}
                      placeholder="Optional transfer note visible to creator"
                      className="rounded-xl text-xs"
                    />
                  </div>
                </div>
              ) : (
                <div className="space-y-4 py-4">
                  {/* Multi-metric breakdown box (strictly metric-derived, read-only amount) */}
                  <div className="p-4 rounded-2xl bg-secondary/50 border border-border/60 space-y-2 text-xs">
                    <p className="font-black text-foreground">
                      Monthly Video Earnings (Above {payingCreator.minWatchHoursRequired}h Threshold)
                    </p>
                    <div className="flex justify-between">
                      <span className="text-muted-foreground">
                        Watch Hours Above Goal ({payingCreator.unpaidWatchHours.toFixed(2)} hrs × {settings?.ratePerWatchHourEtb ?? 20} ETB)
                      </span>
                      <span className="font-bold">
                        {payingCreator.recommendedBreakdown.watchHoursAmountEtb.toFixed(2)} ETB
                      </span>
                    </div>
                    <div className="flex justify-between">
                      <span className="text-muted-foreground">
                        Uncredited Views ({payingCreator.unpaidViews} ÷ 1000 × {settings?.ratePer1kViewsEtb ?? 10} ETB)
                      </span>
                      <span className="font-bold">
                        {payingCreator.recommendedBreakdown.viewsAmountEtb.toFixed(2)} ETB
                      </span>
                    </div>
                    <div className="flex justify-between">
                      <span className="text-muted-foreground">
                        Favorites ({payingCreator.unpaidLikes} × {settings?.ratePerLikeEtb ?? 0.5} ETB)
                      </span>
                      <span className="font-bold">
                        {payingCreator.recommendedBreakdown.likesAmountEtb.toFixed(2)} ETB
                      </span>
                    </div>
                    <div className="flex justify-between">
                      <span className="text-muted-foreground">
                        Completed Plays ({payingCreator.unpaidCompletedViews} × {settings?.bonusPerCompletedViewEtb ?? 0.1} ETB)
                      </span>
                      <span className="font-bold">
                        {payingCreator.recommendedBreakdown.completedBonusEtb.toFixed(2)} ETB
                      </span>
                    </div>
                    <div className="pt-2 border-t border-border/60 flex justify-between text-sm font-black">
                      <span>Metric-Calculated Credit</span>
                      <span className="text-primary">
                        {payingCreator.recommendedBreakdown.totalRecommendedEtb.toFixed(2)} ETB
                      </span>
                    </div>
                  </div>

                  <div className="grid grid-cols-2 gap-3">
                    <div className="space-y-1.5">
                      <Label className="text-xs font-bold">Locked Credit Amount (By Metrics)</Label>
                      <div className="h-9 px-3 rounded-xl border border-primary/30 bg-primary/10 flex items-center text-xs font-black text-primary">
                        {payingCreator.recommendedBreakdown.totalRecommendedEtb.toFixed(2)} ETB
                      </div>
                    </div>
                    <div className="space-y-1.5">
                      <Label className="text-xs font-bold">Projected New Balance</Label>
                      <div className="h-9 px-3 rounded-xl border border-border/70 bg-muted/40 flex items-center text-xs font-black text-emerald-600 dark:text-emerald-400">
                        {(
                          (payingCreator.currentBalance ?? 0) +
                          payingCreator.recommendedBreakdown.totalRecommendedEtb
                        ).toFixed(2)}{" "}
                        ETB
                      </div>
                    </div>
                  </div>

                  <div className="space-y-1.5">
                    <Label className="text-xs font-bold">Credit Note</Label>
                    <Input
                      value={payNotes}
                      onChange={(e) => setPayNotes(e.target.value)}
                      placeholder="e.g. Monthly video earnings settlement"
                      className="rounded-xl text-xs"
                    />
                  </div>
                </div>
              )}

              <DialogFooter>
                <Button
                  type="button"
                  variant="outline"
                  onClick={() => {
                    setPayingCreator(null);
                    setDisbursingRequest(null);
                  }}
                  className="rounded-xl"
                >
                  Cancel
                </Button>
                <Button
                  type="submit"
                  disabled={
                    isSubmittingPay ||
                    (!disbursingRequest &&
                      (!payingCreator.isMonetized ||
                        payingCreator.recommendedBreakdown.totalRecommendedEtb <= 0))
                  }
                  className="rounded-xl bg-primary text-primary-foreground font-extrabold"
                >
                  {isSubmittingPay && <Loader2 className="h-4 w-4 animate-spin mr-1.5" />}
                  {disbursingRequest ? "Confirm & Mark Transferred" : "Credit Calculated Earnings"}
                </Button>
              </DialogFooter>
            </form>
          )}
        </DialogContent>
      </Dialog>
    </div>
  );
}
