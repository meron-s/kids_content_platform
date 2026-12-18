"use client";

import React, { useEffect, useState, use } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { adminService, AdminUserListItem, AdminSubscriptionPlanItem } from "@/services/admin.service";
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
  Users,
  ArrowLeft,
  Mail,
  Phone,
  Calendar,
  ShieldCheck,
  CreditCard,
  Baby,
  Clock,
  Sparkles,
  CheckCircle2,
  XCircle,
  Loader2,
  UserX,
  UserCheck,
  AlertCircle,
  Clapperboard,
  Lock,
  Plus,
} from "lucide-react";
import { toast } from "sonner";

export default function UserDetailPage({
  params,
}: {
  params: Promise<{ id: string }>;
}) {
  const { id } = use(params);
  const router = useRouter();

  const [user, setUser] = useState<any>(null);
  const [isLoading, setIsLoading] = useState(true);
  const [isUpdatingStatus, setIsUpdatingStatus] = useState(false);

  const [plans, setPlans] = useState<AdminSubscriptionPlanItem[]>([]);
  const [isGrantOpen, setIsGrantOpen] = useState(false);
  const [isRevokeOpen, setIsRevokeOpen] = useState(false);
  const [isSubmittingSubscription, setIsSubmittingSubscription] = useState(false);
  const [selectedPlanId, setSelectedPlanId] = useState("");
  const [durationDays, setDurationDays] = useState("");
  const [subscriptionReason, setSubscriptionReason] = useState("");
  const [revokeImmediate, setRevokeImmediate] = useState(true);

  const fetchUser = async () => {
    setIsLoading(true);
    try {
      const data = await adminService.getUser(id);
      setUser(data);
    } catch (err: any) {
      toast.error(err.message || "Failed to load user details");
    } finally {
      setIsLoading(false);
    }
  };

  useEffect(() => {
    fetchUser();
  }, [id]);

  const handleToggleStatus = async () => {
    if (!user) return;
    const nextStatus = user.status === "ACTIVE" ? "SUSPENDED" : "ACTIVE";
    setIsUpdatingStatus(true);
    try {
      await adminService.updateUserStatus(user.id, nextStatus as any);
      toast.success(`User status changed to ${nextStatus}`);
      fetchUser();
    } catch {
      toast.error("Failed to update user status");
    } finally {
      setIsUpdatingStatus(false);
    }
  };

  const handleOpenGrantDialog = async () => {
    setSelectedPlanId("");
    setDurationDays("");
    setSubscriptionReason("");
    setIsGrantOpen(true);

    try {
      const data = await adminService.getSubscriptionPlans();
      setPlans(data);
      setSelectedPlanId(user?.activeSubscription?.plan?.id || data[0]?.id || "");
    } catch (err) {
      toast.error(
        err instanceof Error ? err.message : "Failed to load subscription plans",
      );
    }
  };

  const handleOpenRevokeDialog = () => {
    setSubscriptionReason("");
    setRevokeImmediate(true);
    setIsRevokeOpen(true);
  };

  const handleGrantSubscription = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!user || !selectedPlanId) {
      toast.error("Select a subscription plan");
      return;
    }

    setIsSubmittingSubscription(true);
    try {
      const parsedDuration = durationDays ? Number(durationDays) : undefined;
      await adminService.grantUserSubscription(user.id, {
        planId: selectedPlanId,
        durationDays:
          parsedDuration && Number.isFinite(parsedDuration)
            ? parsedDuration
            : undefined,
        reason: subscriptionReason.trim() || undefined,
      });
      toast.success("Subscription granted successfully");
      setIsGrantOpen(false);
      await fetchUser();
    } catch (err) {
      toast.error(
        err instanceof Error ? err.message : "Failed to grant subscription",
      );
    } finally {
      setIsSubmittingSubscription(false);
    }
  };

  const handleRevokeSubscription = async () => {
    if (!user?.activeSubscription) return;

    setIsSubmittingSubscription(true);
    try {
      await adminService.revokeUserSubscription(user.id, {
        subscriptionId: user.activeSubscription.id,
        immediate: revokeImmediate,
        reason: subscriptionReason.trim() || undefined,
      });
      toast.success(
        revokeImmediate
          ? "Subscription revoked"
          : "Subscription will end at the current period",
      );
      setIsRevokeOpen(false);
      await fetchUser();
    } catch (err) {
      toast.error(
        err instanceof Error ? err.message : "Failed to revoke subscription",
      );
    } finally {
      setIsSubmittingSubscription(false);
    }
  };

  if (isLoading) {
    return (
      <div className="flex flex-col items-center justify-center p-24 text-center space-y-3">
        <Loader2 className="h-8 w-8 animate-spin text-primary" />
        <p className="text-xs text-muted-foreground font-semibold">Loading user details...</p>
      </div>
    );
  }

  if (!user) {
    return (
      <div className="p-12 text-center space-y-4">
        <AlertCircle className="h-12 w-12 text-destructive mx-auto" />
        <h2 className="text-xl font-bold">User Not Found</h2>
        <Button onClick={() => router.push("/dashboard/users")} variant="outline">
          Back to Users Directory
        </Button>
      </div>
    );
  }

  const profileName =
    user.parentProfile?.fullName || user.creatorProfile?.displayName || "System Account";
  const children = user.parentProfile?.children || [];
  const subscriptions = user.parentProfile?.subscriptions || [];
  const transactions = user.parentProfile?.paymentTransactions || [];
  const activeSub = user.activeSubscription;
  const selectedPlan = plans.find((plan) => plan.id === selectedPlanId);
  const defaultDurationDays =
    selectedPlan?.interval === "QUARTERLY"
      ? 90
      : selectedPlan?.interval === "ANNUAL"
        ? 365
        : 30;

  return (
    <div className="space-y-6 max-w-6xl mx-auto pb-12">
      {/* Top Navigation */}
      <div className="flex items-center justify-between">
        <Link
          href="/dashboard/users"
          className="inline-flex items-center text-xs font-bold text-muted-foreground hover:text-foreground transition gap-1.5"
        >
          <ArrowLeft className="h-4 w-4" />
          Back to User Directory
        </Link>

        <Button
          size="sm"
          variant="outline"
          disabled={isUpdatingStatus}
          onClick={handleToggleStatus}
          className={`text-xs font-bold rounded-xl h-9 px-4 cursor-pointer ${
            user.status === "ACTIVE"
              ? "border-destructive/30 text-destructive hover:bg-destructive/10"
              : "border-primary/40 text-primary hover:bg-primary/10"
          }`}
        >
          {isUpdatingStatus ? (
            <Loader2 className="h-3.5 w-3.5 animate-spin mr-1" />
          ) : user.status === "ACTIVE" ? (
            <>
              <UserX className="h-3.5 w-3.5 mr-1.5" />
              Suspend User
            </>
          ) : (
            <>
              <UserCheck className="h-3.5 w-3.5 mr-1.5" />
              Reactivate User
            </>
          )}
        </Button>
      </div>

      {/* Main Profile Header Card */}
      <div className="bg-card/70 backdrop-blur-md p-6 rounded-3xl border border-border/80 shadow-xs flex flex-col md:flex-row items-start md:items-center justify-between gap-6">
        <div className="flex items-center gap-4">
          <div className="h-16 w-16 rounded-3xl bg-primary/20 text-[#2D5A07] dark:text-primary flex items-center justify-center font-black text-2xl border border-primary/30">
            {profileName.charAt(0).toUpperCase()}
          </div>
          <div className="space-y-1">
            <div className="flex items-center gap-2.5 flex-wrap">
              <h1 className="text-2xl font-black text-foreground">{profileName}</h1>
              <Badge
                className={`text-xs font-bold rounded-lg px-2.5 py-0.5 ${
                  user.role === "PARENT"
                    ? "bg-emerald-500/15 text-emerald-600 dark:text-emerald-400 border-emerald-500/30"
                    : user.role === "CREATOR"
                    ? "bg-blue-500/15 text-blue-600 dark:text-blue-400 border-blue-500/30"
                    : "bg-purple-500/15 text-purple-600 dark:text-purple-400 border-purple-500/30"
                }`}
              >
                {user.role}
              </Badge>
              {user.status === "ACTIVE" ? (
                <Badge className="bg-emerald-500/15 text-emerald-600 dark:text-emerald-400 border-emerald-500/30 text-xs font-semibold rounded-lg px-2.5 py-0.5">
                  Active
                </Badge>
              ) : (
                <Badge className="bg-destructive/15 text-destructive border-destructive/30 text-xs font-semibold rounded-lg px-2.5 py-0.5">
                  {user.status}
                </Badge>
              )}
            </div>
            <div className="flex items-center gap-4 text-xs text-muted-foreground flex-wrap pt-0.5">
              <span className="flex items-center gap-1.5 font-medium">
                <Mail className="h-3.5 w-3.5 text-muted-foreground" />
                {user.email || "No email registered"}
              </span>
              {user.phone && (
                <span className="flex items-center gap-1.5 font-medium">
                  <Phone className="h-3.5 w-3.5 text-muted-foreground" />
                  {user.phone}
                </span>
              )}
              <span className="flex items-center gap-1.5">
                <Calendar className="h-3.5 w-3.5 text-muted-foreground" />
                Joined: {new Date(user.createdAt).toLocaleDateString()}
              </span>
              {user.hasParentPin && (
                <span className="flex items-center gap-1 text-emerald-600 font-semibold">
                  <Lock className="h-3.5 w-3.5" />
                  Parent PIN Set
                </span>
              )}
            </div>
          </div>
        </div>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        {/* Left Column (2 Cols): Family & Children or Creator Studio */}
        <div className="lg:col-span-2 space-y-6">
          {/* Children Profiles Card (For Parents) */}
          {user.role === "PARENT" && (
            <div className="bg-card rounded-3xl border border-border/80 p-6 space-y-4">
              <div className="flex items-center justify-between border-b border-border/60 pb-3">
                <h3 className="text-base font-bold text-foreground flex items-center gap-2">
                  <Baby className="h-5 w-5 text-primary" />
                  Child Profiles ({children.length})
                </h3>
                <span className="text-xs text-muted-foreground font-semibold">
                  Controlled by Parent PIN
                </span>
              </div>

              {children.length === 0 ? (
                <div className="p-8 text-center text-xs text-muted-foreground">
                  No active child profiles created yet.
                </div>
              ) : (
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  {children.map((child: any) => (
                    <div
                      key={child.id}
                      className="p-4 rounded-2xl bg-muted/30 border border-border/70 flex items-center gap-3.5"
                    >
                      {child.avatarUrl ? (
                        <img
                          src={child.avatarUrl}
                          alt={child.nickname}
                          className="h-12 w-12 rounded-2xl object-cover border border-border/70 shrink-0"
                        />
                      ) : (
                        <div className="h-12 w-12 rounded-2xl bg-primary/20 text-[#2D5A07] dark:text-primary flex items-center justify-center font-bold text-lg shrink-0">
                          {child.nickname.charAt(0).toUpperCase()}
                        </div>
                      )}
                      <div className="min-w-0 flex-1 space-y-1">
                        <div className="flex items-center justify-between">
                          <h4 className="font-extrabold text-sm text-foreground truncate">
                            {child.nickname}
                          </h4>
                          <Badge variant="outline" className="text-[10px] font-bold">
                            {child.ageBand}
                          </Badge>
                        </div>
                        <div className="flex items-center gap-2 text-[11px] text-muted-foreground">
                          <Clock className="h-3 w-3" />
                          <span>Limit: {child.dailyLimitMin ? `${child.dailyLimitMin} mins` : "Unlimited"}</span>
                          <span>•</span>
                          <span>Lang: {child.languagePref === "am" ? "አማርኛ" : "English"}</span>
                        </div>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>
          )}

          {/* Creator Profile Card (If Creator) */}
          {user.creatorProfile && (
            <div className="bg-card rounded-3xl border border-border/80 p-6 space-y-4">
              <div className="flex items-center justify-between border-b border-border/60 pb-3">
                <h3 className="text-base font-bold text-foreground flex items-center gap-2">
                  <Clapperboard className="h-5 w-5 text-blue-500" />
                  Creator Studio Details
                </h3>
                <Badge className="bg-blue-500/15 text-blue-600 dark:text-blue-400 border-blue-500/30 text-xs">
                  {user.creatorProfile.status}
                </Badge>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 text-xs">
                <div>
                  <p className="text-muted-foreground font-semibold">Studio / Channel Name</p>
                  <p className="font-extrabold text-foreground text-sm mt-0.5">
                    {user.creatorProfile.displayName}
                  </p>
                </div>
                <div>
                  <p className="text-muted-foreground font-semibold">Payout Method</p>
                  <p className="font-bold text-foreground mt-0.5">
                    {user.creatorProfile.paymentPref || "Telebirr"}
                  </p>
                </div>
                <div>
                  <p className="text-muted-foreground font-semibold">Account / IBAN</p>
                  <p className="font-mono text-foreground mt-0.5">
                    {user.creatorProfile.paymentAccount || "Not configured"}
                  </p>
                </div>
                <div>
                  <p className="text-muted-foreground font-semibold">Mobile Payout Phone</p>
                  <p className="font-mono text-foreground mt-0.5">
                    {user.creatorProfile.paymentPhone || "Not configured"}
                  </p>
                </div>
                <div className="sm:col-span-2">
                  <p className="text-muted-foreground font-semibold">Creator Bio</p>
                  <p className="text-foreground/90 mt-1 leading-relaxed bg-muted/30 p-3 rounded-xl border border-border/60">
                    {user.creatorProfile.bio || "No bio provided."}
                  </p>
                </div>
              </div>
            </div>
          )}

          {/* Payment Transactions History Card */}
          <div className="bg-card rounded-3xl border border-border/80 p-6 space-y-4">
            <h3 className="text-base font-bold text-foreground flex items-center gap-2 border-b border-border/60 pb-3">
              <CreditCard className="h-5 w-5 text-primary" />
              Recent Payment Transactions ({transactions.length})
            </h3>

            {transactions.length === 0 ? (
              <div className="p-8 text-center text-xs text-muted-foreground">
                No billing transactions recorded for this account.
              </div>
            ) : (
              <div className="overflow-x-auto">
                <table className="w-full text-left text-xs border-collapse">
                  <thead>
                    <tr className="border-b border-border/60 text-muted-foreground uppercase text-[10px] font-bold">
                      <th className="py-2.5 px-3">Reference</th>
                      <th className="py-2.5 px-3">Gateway</th>
                      <th className="py-2.5 px-3">Amount</th>
                      <th className="py-2.5 px-3">Status</th>
                      <th className="py-2.5 px-3">Date</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-border/50">
                    {transactions.map((tx: any) => (
                      <tr key={tx.id} className="hover:bg-muted/20">
                        <td className="py-2.5 px-3 font-mono font-bold text-foreground">
                          {tx.reference}
                        </td>
                        <td className="py-2.5 px-3">
                          <Badge variant="outline" className="text-[10px]">
                            {tx.gateway}
                          </Badge>
                        </td>
                        <td className="py-2.5 px-3 font-extrabold text-foreground">
                          {tx.currency === "ETB" ? `${tx.amount} ETB` : `$${tx.amount}`}
                        </td>
                        <td className="py-2.5 px-3">
                          <Badge
                            className={`text-[10px] ${
                              tx.status === "COMPLETED" || tx.status === "SUCCESS"
                                ? "bg-emerald-500/15 text-emerald-600 border-emerald-500/30"
                                : "bg-muted text-muted-foreground"
                            }`}
                          >
                            {tx.status}
                          </Badge>
                        </td>
                        <td className="py-2.5 px-3 text-muted-foreground">
                          {new Date(tx.createdAt).toLocaleDateString()}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        </div>

        {/* Right Column (1 Col): Subscription Status Card */}
        <div className="space-y-6">
          <div className="bg-card rounded-3xl border border-border/80 p-6 space-y-4">
            <div className="flex items-center justify-between gap-2 border-b border-border/60 pb-3">
              <h3 className="text-base font-bold text-foreground flex items-center gap-2">
                <Sparkles className="h-5 w-5 text-primary" />
                Subscription Status
              </h3>
              {user.parentProfile && (
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  onClick={handleOpenGrantDialog}
                  className="text-xs font-bold rounded-xl h-8 gap-1.5"
                >
                  <Plus className="h-3.5 w-3.5" />
                  {activeSub?.isActive ? "Extend" : "Add"}
                </Button>
              )}
            </div>

            {activeSub ? (
              <div className="space-y-4">
                <div className="p-4 rounded-2xl bg-emerald-500/10 border border-emerald-500/30 space-y-2">
                  <div className="flex items-center justify-between">
                    <span className="text-xs font-bold text-emerald-600 dark:text-emerald-400">
                      ★ Active Subscriber
                    </span>
                    <Badge className="bg-emerald-500/20 text-emerald-600 dark:text-emerald-400 text-[10px] font-bold">
                      {activeSub.daysRemaining} days left
                    </Badge>
                  </div>
                  <h4 className="text-lg font-black text-foreground">
                    {activeSub.plan.name}
                  </h4>
                  <p className="text-xs text-muted-foreground">
                    Billing Interval: <span className="font-bold text-foreground">{activeSub.plan.interval}</span>
                  </p>
                  <p className="text-xs text-muted-foreground">
                    Price: <span className="font-bold text-foreground">{activeSub.plan.priceEtb} ETB / ${activeSub.plan.priceUsd} USD</span>
                  </p>
                </div>

                <div className="text-xs space-y-2 text-muted-foreground">
                  <div className="flex justify-between">
                    <span>Started:</span>
                    <span className="font-semibold text-foreground">
                      {new Date(activeSub.startDate).toLocaleDateString()}
                    </span>
                  </div>
                  <div className="flex justify-between">
                    <span>Expires:</span>
                    <span className="font-semibold text-foreground">
                      {new Date(activeSub.endDate).toLocaleDateString()}
                    </span>
                  </div>
                  <div className="flex justify-between">
                    <span>Auto Renew:</span>
                    <span className="font-semibold text-foreground">
                      {activeSub.autoRenew ? "Enabled" : "Disabled"}
                    </span>
                  </div>
                </div>

                {activeSub.isActive && (
                  <Button
                    type="button"
                    variant="outline"
                    onClick={handleOpenRevokeDialog}
                    className="w-full border-destructive/30 text-destructive hover:bg-destructive/10 text-xs font-bold rounded-xl h-9"
                  >
                    <XCircle className="h-3.5 w-3.5 mr-1.5" />
                    Revoke Subscription
                  </Button>
                )}
              </div>
            ) : (
              <div className="p-6 rounded-2xl bg-muted/40 text-center space-y-2 border border-border/60">
                <p className="text-xs font-bold text-muted-foreground">
                  No Active Subscription
                </p>
                <p className="text-[11px] text-muted-foreground">
                  This user is not subscribed or has an expired pass.
                </p>
              </div>
            )}
          </div>

          {/* Account Metadata Card */}
          <div className="bg-card rounded-3xl border border-border/80 p-6 space-y-3 text-xs">
            <h4 className="font-bold text-foreground border-b border-border/60 pb-2">
              System Identifiers
            </h4>
            <div className="space-y-2 text-muted-foreground">
              <div>
                <span className="block text-[10px] uppercase font-bold text-muted-foreground">User ID</span>
                <span className="font-mono text-foreground select-all">{user.id}</span>
              </div>
              <div>
                <span className="block text-[10px] uppercase font-bold text-muted-foreground">Email Verified</span>
                <span className="font-semibold text-foreground">
                  {user.emailVerifiedAt ? new Date(user.emailVerifiedAt).toLocaleString() : "Not Verified"}
                </span>
              </div>
              <div>
                <span className="block text-[10px] uppercase font-bold text-muted-foreground">Registered At</span>
                <span className="font-semibold text-foreground">
                  {new Date(user.createdAt).toLocaleString()}
                </span>
              </div>
            </div>
          </div>
        </div>
      </div>

      {/* Grant / Extend Subscription Modal */}
      <Dialog open={isGrantOpen} onOpenChange={setIsGrantOpen}>
        <DialogContent className="sm:max-w-[460px]">
          <DialogHeader>
            <DialogTitle className="flex items-center gap-2">
              <Sparkles className="h-5 w-5 text-primary" />
              {activeSub?.isActive ? "Extend Subscription" : "Grant Subscription"}
            </DialogTitle>
            <DialogDescription>
              Manually activate a paid plan for {profileName}. No payment is
              recorded and the parent is notified.
            </DialogDescription>
          </DialogHeader>

          <form onSubmit={handleGrantSubscription} className="space-y-4 py-1">
            <div className="space-y-1.5">
              <Label htmlFor="grant-plan">Subscription Plan</Label>
              <select
                id="grant-plan"
                value={selectedPlanId}
                onChange={(e) => setSelectedPlanId(e.target.value)}
                required
                className="h-9 w-full rounded-lg border border-input bg-transparent px-2.5 text-sm outline-none focus-visible:border-ring focus-visible:ring-3 focus-visible:ring-ring/50 dark:bg-input/30"
              >
                <option value="" disabled>
                  {plans.length === 0 ? "Loading plans..." : "Select a plan"}
                </option>
                {plans.map((plan) => (
                  <option key={plan.id} value={plan.id}>
                    {plan.name} · {plan.interval} · {plan.priceEtb} ETB
                  </option>
                ))}
              </select>
            </div>

            <div className="space-y-1.5">
              <Label htmlFor="grant-duration">Duration override (days)</Label>
              <Input
                id="grant-duration"
                type="number"
                min={1}
                max={3650}
                placeholder={`Defaults to ${defaultDurationDays} days for this plan`}
                value={durationDays}
                onChange={(e) => setDurationDays(e.target.value)}
              />
              <p className="text-[11px] text-muted-foreground">
                Leave empty to use the plan&apos;s standard duration. When the
                same plan is already active, the extra time is added to its
                current end date.
              </p>
            </div>

            <div className="space-y-1.5">
              <Label htmlFor="grant-reason">Reason (optional)</Label>
              <Input
                id="grant-reason"
                placeholder="e.g. support compensation, partner promo"
                value={subscriptionReason}
                onChange={(e) => setSubscriptionReason(e.target.value)}
              />
            </div>

            <DialogFooter className="pt-2">
              <Button
                type="button"
                variant="outline"
                onClick={() => setIsGrantOpen(false)}
                disabled={isSubmittingSubscription}
              >
                Cancel
              </Button>
              <Button
                type="submit"
                disabled={isSubmittingSubscription || !selectedPlanId}
                className="gap-1.5"
              >
                {isSubmittingSubscription ? (
                  <>
                    <Loader2 className="h-4 w-4 animate-spin" />
                    Saving...
                  </>
                ) : (
                  <>
                    <CheckCircle2 className="h-4 w-4" />
                    {activeSub?.isActive ? "Extend Subscription" : "Grant Subscription"}
                  </>
                )}
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      {/* Revoke Subscription Modal */}
      <Dialog open={isRevokeOpen} onOpenChange={setIsRevokeOpen}>
        <DialogContent className="sm:max-w-[440px]">
          <DialogHeader>
            <DialogTitle className="flex items-center gap-2">
              <XCircle className="h-5 w-5 text-destructive" />
              Revoke Subscription
            </DialogTitle>
            <DialogDescription>
              {activeSub?.plan?.name} for {profileName}. This action is
              recorded in the admin audit log.
            </DialogDescription>
          </DialogHeader>

          <div className="space-y-4 py-1">
            <label className="flex items-start gap-2.5 rounded-xl border border-border/70 p-3 cursor-pointer">
              <input
                type="checkbox"
                checked={revokeImmediate}
                onChange={(e) => setRevokeImmediate(e.target.checked)}
                className="mt-0.5 h-4 w-4 accent-destructive"
              />
              <span className="text-xs">
                <span className="block font-bold text-foreground">
                  Revoke immediately
                </span>
                <span className="text-muted-foreground">
                  {revokeImmediate
                    ? "Access is removed now."
                    : `Access continues until ${activeSub ? new Date(activeSub.endDate).toLocaleDateString() : "the current end date"}, and auto-renew is disabled.`}
                </span>
              </span>
            </label>

            <div className="space-y-1.5">
              <Label htmlFor="revoke-reason">Reason (optional)</Label>
              <Input
                id="revoke-reason"
                placeholder="e.g. refund issued, payment reversed"
                value={subscriptionReason}
                onChange={(e) => setSubscriptionReason(e.target.value)}
              />
            </div>
          </div>

          <DialogFooter>
            <Button
              type="button"
              variant="outline"
              onClick={() => setIsRevokeOpen(false)}
              disabled={isSubmittingSubscription}
            >
              Cancel
            </Button>
            <Button
              type="button"
              variant="destructive"
              onClick={handleRevokeSubscription}
              disabled={isSubmittingSubscription}
              className="gap-1.5"
            >
              {isSubmittingSubscription ? (
                <>
                  <Loader2 className="h-4 w-4 animate-spin" />
                  Revoking...
                </>
              ) : (
                <>
                  <XCircle className="h-4 w-4" />
                  Revoke Subscription
                </>
              )}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </div>
  );
}
