"use client";

import React, { useEffect, useState } from "react";
import {
  adminService,
  AdminPaymentReceiptItem,
  AdminPaymentSettings,
  AdminSubscriptionPlanItem,
  InternationalPaymentAccount,
} from "@/services/admin.service";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Badge } from "@/components/ui/badge";
import { Card, CardContent } from "@/components/ui/card";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import {
  CreditCardIcon,
  PencilIcon,
  RefreshCwIcon,
  CheckCircle2Icon,
  Loader2Icon,
  DollarSignIcon,
  CoinsIcon,
  ShieldCheckIcon,
  UsersIcon,
  SmartphoneIcon,
  SparklesIcon,
  LandmarkIcon,
  SaveIcon,
  PlusIcon,
  ImageIcon,
  EyeIcon,
  XCircleIcon,
  GlobeIcon,
  Trash2Icon,
  UploadIcon,
  CheckIcon,
} from "lucide-react";
import { toast } from "sonner";

export default function SubscriptionsPricingPage() {
  const [plans, setPlans] = useState<AdminSubscriptionPlanItem[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [isDialogOpen, setIsDialogOpen] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);

  // Edit State
  const [editingPlan, setEditingPlan] = useState<AdminSubscriptionPlanItem | null>(null);
  const [name, setName] = useState("");
  const [description, setDescription] = useState("");
  const [priceEtb, setPriceEtb] = useState<string>("");
  const [priceUsd, setPriceUsd] = useState<string>("");
  const [trialDays, setTrialDays] = useState<string>("0");
  const [maxDevices, setMaxDevices] = useState<string>("2");
  const [maxChildren, setMaxChildren] = useState<string>("4");
  const [isActive, setIsActive] = useState<boolean>(true);

  // Payment Accounts Configuration State (Ethiopia: Telebirr & CBE + International)
  const [telebirrAccount, setTelebirrAccount] = useState("");
  const [telebirrAccountName, setTelebirrAccountName] = useState("");
  const [telebirrLogoUrl, setTelebirrLogoUrl] = useState("");
  const [cbeAccount, setCbeAccount] = useState("");
  const [cbeAccountName, setCbeAccountName] = useState("");
  const [cbeLogoUrl, setCbeLogoUrl] = useState("");
  const [internationalAccounts, setInternationalAccounts] = useState<InternationalPaymentAccount[]>([]);
  const [isSavingAccounts, setIsSavingAccounts] = useState(false);

  // Add / Edit Receiving Account Modal State (Ethiopia & International)
  const [editingAccountProvider, setEditingAccountProvider] = useState<
    "TELEBIRR" | "CBE_BIRR" | "INTERNATIONAL" | null
  >(null);
  const [editingIntlId, setEditingIntlId] = useState<string | null>(null);
  const [draftMethodName, setDraftMethodName] = useState("");
  const [draftAccountNumber, setDraftAccountNumber] = useState("");
  const [draftAccountName, setDraftAccountName] = useState("");
  const [draftInstructions, setDraftInstructions] = useState("");
  const [draftLogoUrl, setDraftLogoUrl] = useState("");

  // Uploaded Payment Screenshots State
  const [receipts, setReceipts] = useState<AdminPaymentReceiptItem[]>([]);
  const [isLoadingReceipts, setIsLoadingReceipts] = useState(false);
  const [receiptStatusFilter, setReceiptStatusFilter] = useState<string>("ALL");
  const [receiptProviderFilter, setReceiptProviderFilter] = useState<string>("ALL");
  const [selectedReceipt, setSelectedReceipt] = useState<AdminPaymentReceiptItem | null>(null);
  const [reviewingReceiptId, setReviewingReceiptId] = useState<string | null>(null);

  const fetchReceipts = async (
    statusFilter = receiptStatusFilter,
    providerFilter = receiptProviderFilter,
  ) => {
    setIsLoadingReceipts(true);
    try {
      const res = await adminService.getPaymentReceipts({
        status: statusFilter,
        provider: providerFilter,
        limit: 50,
      });
      setReceipts(res.items || []);
    } catch {
      // ignore initial fail if table empty
    } finally {
      setIsLoadingReceipts(false);
    }
  };

  const fetchPlans = async () => {
    setIsLoading(true);
    try {
      const [plansData, paymentAccounts] = await Promise.all([
        adminService.getSubscriptionPlans(),
        adminService.getPaymentSettings().catch<AdminPaymentSettings | null>(() => null),
        fetchReceipts(),
      ]);
      setPlans(plansData);
      if (paymentAccounts) {
        setTelebirrAccount(paymentAccounts.telebirrAccount || "");
        setTelebirrAccountName(paymentAccounts.telebirrAccountName || "");
        setTelebirrLogoUrl(paymentAccounts.telebirrLogoUrl || "");
        setCbeAccount(paymentAccounts.cbeAccount || "");
        setCbeAccountName(paymentAccounts.cbeAccountName || "");
        setCbeLogoUrl(paymentAccounts.cbeLogoUrl || "");
        setInternationalAccounts(paymentAccounts.internationalAccounts || []);
      }
    } catch (err: any) {
      toast.error(err.message || "Failed to load subscription plans");
    } finally {
      setIsLoading(false);
    }
  };

  const openAccountDialog = (
    provider: "TELEBIRR" | "CBE_BIRR" | "INTERNATIONAL",
    intlAccount?: InternationalPaymentAccount,
  ) => {
    setEditingAccountProvider(provider);
    if (provider === "TELEBIRR") {
      setEditingIntlId(null);
      setDraftMethodName("Telebirr");
      setDraftAccountNumber(telebirrAccount);
      setDraftAccountName(telebirrAccountName);
      setDraftInstructions("");
      setDraftLogoUrl(telebirrLogoUrl);
    } else if (provider === "CBE_BIRR") {
      setEditingIntlId(null);
      setDraftMethodName("CBE");
      setDraftAccountNumber(cbeAccount);
      setDraftAccountName(cbeAccountName);
      setDraftInstructions("");
      setDraftLogoUrl(cbeLogoUrl);
    } else {
      setEditingIntlId(intlAccount?.id || null);
      setDraftMethodName(intlAccount?.name || "");
      setDraftAccountNumber(intlAccount?.accountNumber || "");
      setDraftAccountName(intlAccount?.accountName || "");
      setDraftInstructions(intlAccount?.instructions || "");
      setDraftLogoUrl(intlAccount?.logoUrl || "");
    }
  };

  const handleLogoFileChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    if (file.size > 2 * 1024 * 1024) {
      toast.error("Logo image must be under 2 MB");
      return;
    }
    const reader = new FileReader();
    reader.onload = () => {
      if (typeof reader.result === "string") {
        setDraftLogoUrl(reader.result);
      }
    };
    reader.readAsDataURL(file);
  };

  const handleSavePaymentAccountModal = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!editingAccountProvider) return;

    const trimmedNumber = draftAccountNumber.trim();
    const trimmedName = draftAccountName.trim();
    if (!trimmedNumber) {
      toast.error("Please enter an account number or payment ID");
      return;
    }

    let nextIntlAccounts = internationalAccounts;
    if (editingAccountProvider === "INTERNATIONAL") {
      const trimmedMethod = draftMethodName.trim();
      if (!trimmedMethod) {
        toast.error("Please enter a payment method name");
        return;
      }
      const nextItem: InternationalPaymentAccount = {
        id: editingIntlId || `intl-${Date.now()}`,
        name: trimmedMethod,
        accountNumber: trimmedNumber,
        accountName: trimmedName,
        instructions: draftInstructions.trim(),
        logoUrl: draftLogoUrl.trim(),
      };
      nextIntlAccounts = editingIntlId
        ? internationalAccounts.map((m) => (m.id === editingIntlId ? nextItem : m))
        : [...internationalAccounts, nextItem];
    }

    setIsSavingAccounts(true);
    try {
      const updated = await adminService.updatePaymentSettings({
        telebirrAccount:
          editingAccountProvider === "TELEBIRR" ? trimmedNumber : telebirrAccount.trim(),
        telebirrAccountName:
          editingAccountProvider === "TELEBIRR" ? trimmedName : telebirrAccountName.trim(),
        telebirrLogoUrl:
          editingAccountProvider === "TELEBIRR" ? draftLogoUrl.trim() : telebirrLogoUrl,
        cbeAccount:
          editingAccountProvider === "CBE_BIRR" ? trimmedNumber : cbeAccount.trim(),
        cbeAccountName:
          editingAccountProvider === "CBE_BIRR" ? trimmedName : cbeAccountName.trim(),
        cbeLogoUrl: editingAccountProvider === "CBE_BIRR" ? draftLogoUrl.trim() : cbeLogoUrl,
        internationalAccounts: nextIntlAccounts,
      });
      setTelebirrAccount(updated.telebirrAccount || "");
      setTelebirrAccountName(updated.telebirrAccountName || "");
      setTelebirrLogoUrl(updated.telebirrLogoUrl || "");
      setCbeAccount(updated.cbeAccount || "");
      setCbeAccountName(updated.cbeAccountName || "");
      setCbeLogoUrl(updated.cbeLogoUrl || "");
      setInternationalAccounts(updated.internationalAccounts || []);
      setEditingAccountProvider(null);
      toast.success("Receiving payment account saved!");
    } catch (err: any) {
      toast.error(err.message || "Failed to save payment account");
    } finally {
      setIsSavingAccounts(false);
    }
  };

  const handleDeleteInternationalAccount = async (id: string) => {
    const nextIntlAccounts = internationalAccounts.filter((m) => m.id !== id);
    setIsSavingAccounts(true);
    try {
      const updated = await adminService.updatePaymentSettings({
        telebirrAccount: telebirrAccount.trim(),
        telebirrAccountName: telebirrAccountName.trim(),
        telebirrLogoUrl,
        cbeAccount: cbeAccount.trim(),
        cbeAccountName: cbeAccountName.trim(),
        cbeLogoUrl,
        internationalAccounts: nextIntlAccounts,
      });
      setInternationalAccounts(updated.internationalAccounts || []);
      toast.success("International account removed");
    } catch (err: any) {
      toast.error(err.message || "Failed to remove account");
    } finally {
      setIsSavingAccounts(false);
    }
  };

  const handleApproveReceipt = async (item: AdminPaymentReceiptItem) => {
    setReviewingReceiptId(item.id);
    try {
      await adminService.approvePaymentReceipt(item.id);
      toast.success(`Approved receipt ${item.reference} and activated subscription`);
      if (selectedReceipt?.id === item.id) setSelectedReceipt(null);
      await fetchReceipts();
    } catch (err: any) {
      toast.error(err.message || "Failed to approve payment receipt");
    } finally {
      setReviewingReceiptId(null);
    }
  };

  const handleRejectReceipt = async (item: AdminPaymentReceiptItem) => {
    setReviewingReceiptId(item.id);
    try {
      await adminService.rejectPaymentReceipt(
        item.id,
        "Payment could not be confirmed by admin",
      );
      toast.success(`Rejected receipt ${item.reference}`);
      if (selectedReceipt?.id === item.id) setSelectedReceipt(null);
      await fetchReceipts();
    } catch (err: any) {
      toast.error(err.message || "Failed to reject payment receipt");
    } finally {
      setReviewingReceiptId(null);
    }
  };

  useEffect(() => {
    fetchPlans();
  }, []);

  useEffect(() => {
    fetchReceipts(receiptStatusFilter, receiptProviderFilter);
  }, [receiptStatusFilter, receiptProviderFilter]);

  const handleOpenEdit = (plan: AdminSubscriptionPlanItem) => {
    setEditingPlan(plan);
    setName(plan.name);
    setDescription(plan.description || "");
    setPriceEtb(plan.priceEtb?.toString() || "");
    setPriceUsd(plan.priceUsd?.toString() || "");
    setTrialDays(plan.trialDays?.toString() || "0");
    setMaxDevices(plan.maxDevices?.toString() || "2");
    setMaxChildren(plan.maxChildren?.toString() || "4");
    setIsActive(plan.isActive);
    setIsDialogOpen(true);
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!editingPlan) return;

    const numEtb = parseFloat(priceEtb);
    const numUsd = parseFloat(priceUsd);

    if (isNaN(numEtb) || numEtb < 0) {
      toast.error("Please enter a valid price in Ethiopian Birr (ETB)");
      return;
    }
    if (isNaN(numUsd) || numUsd < 0) {
      toast.error("Please enter a valid price in US Dollars (USD)");
      return;
    }

    setIsSubmitting(true);
    try {
      await adminService.updateSubscriptionPlan(editingPlan.id, {
        name: name.trim(),
        description: description.trim(),
        priceEtb: numEtb,
        priceUsd: numUsd,
        trialDays: parseInt(trialDays, 10) || 0,
        maxDevices: parseInt(maxDevices, 10) || 2,
        maxChildren: parseInt(maxChildren, 10) || 4,
        isActive,
      });

      toast.success(`Pricing for "${name}" updated successfully!`);
      setIsDialogOpen(false);
      setEditingPlan(null);
      await fetchPlans();
    } catch (err: any) {
      toast.error(err.message || "Failed to update subscription plan");
    } finally {
      setIsSubmitting(false);
    }
  };

  const monthlyPlan = plans.find((p) => p.interval === "MONTHLY");
  const quarterlyPlan = plans.find((p) => p.interval === "QUARTERLY");
  const annualPlan = plans.find((p) => p.interval === "ANNUAL");

  return (
    <div className="space-y-6">
      {/* Top Header */}
      <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-foreground flex items-center gap-2">
            <CreditCardIcon className="h-6 w-6 text-primary" />
            Subscription Plans & Pricing
          </h1>
          <p className="text-sm text-muted-foreground">
            Configure receiving Telebirr & CBE accounts (verified via Links.et) and mobile subscription pricing in ETB.
          </p>
        </div>
        <Button
          variant="outline"
          size="sm"
          onClick={fetchPlans}
          disabled={isLoading}
          className="gap-2"
        >
          <RefreshCwIcon className={`h-4 w-4 ${isLoading ? "animate-spin" : ""}`} />
          Refresh
        </Button>
      </div>

      {/* Summary Stat Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <Card className="border-border/60 shadow-sm bg-card/60 backdrop-blur">
          <CardContent className="p-4 flex items-center justify-between">
            <div>
              <p className="text-xs font-medium text-muted-foreground uppercase tracking-wider">
                Total Configured Plans
              </p>
              <h3 className="text-2xl font-bold mt-1 text-foreground">
                {plans.length}
              </h3>
              <p className="text-xs text-muted-foreground mt-0.5">
                {plans.filter((p) => p.isActive).length} active tiers
              </p>
            </div>
            <div className="h-10 w-10 rounded-full bg-primary/10 flex items-center justify-center text-primary">
              <ShieldCheckIcon className="h-5 w-5" />
            </div>
          </CardContent>
        </Card>

        <Card className="border-border/60 shadow-sm bg-card/60 backdrop-blur">
          <CardContent className="p-4 flex items-center justify-between">
            <div>
              <p className="text-xs font-medium text-muted-foreground uppercase tracking-wider">
                Monthly Pass
              </p>
              <h3 className="text-xl font-bold mt-1 text-emerald-600 dark:text-emerald-400">
                {monthlyPlan ? `${Number(monthlyPlan.priceEtb)} ETB / $${monthlyPlan.priceUsd ?? 1.99}` : "--"}
              </h3>
              <p className="text-xs text-muted-foreground mt-0.5">
                Default parent mobile tier
              </p>
            </div>
            <div className="h-10 w-10 rounded-full bg-emerald-500/10 flex items-center justify-center text-emerald-600">
              <CoinsIcon className="h-5 w-5" />
            </div>
          </CardContent>
        </Card>

        <Card className="border-border/60 shadow-sm bg-card/60 backdrop-blur">
          <CardContent className="p-4 flex items-center justify-between">
            <div>
              <p className="text-xs font-medium text-muted-foreground uppercase tracking-wider">
                Quarterly Pass
              </p>
              <h3 className="text-xl font-bold mt-1 text-blue-600 dark:text-blue-400">
                {quarterlyPlan ? `${Number(quarterlyPlan.priceEtb)} ETB / $${quarterlyPlan.priceUsd ?? 4.99}` : "--"}
              </h3>
              <p className="text-xs text-muted-foreground mt-0.5">
                90-day family bundle
              </p>
            </div>
            <div className="h-10 w-10 rounded-full bg-blue-500/10 flex items-center justify-center text-blue-600">
              <SparklesIcon className="h-5 w-5" />
            </div>
          </CardContent>
        </Card>

        <Card className="border-border/60 shadow-sm bg-card/60 backdrop-blur">
          <CardContent className="p-4 flex items-center justify-between">
            <div>
              <p className="text-xs font-medium text-muted-foreground uppercase tracking-wider">
                Annual VIP Pass
              </p>
              <h3 className="text-xl font-bold mt-1 text-purple-600 dark:text-purple-400">
                {annualPlan ? `${Number(annualPlan.priceEtb)} ETB / $${annualPlan.priceUsd ?? 19.99}` : "--"}
              </h3>
              <p className="text-xs text-muted-foreground mt-0.5">
                365-day best value pass
              </p>
            </div>
            <div className="h-10 w-10 rounded-full bg-purple-500/10 flex items-center justify-center text-purple-600">
              <DollarSignIcon className="h-5 w-5" />
            </div>
          </CardContent>
        </Card>
      </div>

      {/* Receiving Payment Accounts Card (Ethiopia & International) */}
      <Card className="border-border/60 shadow-sm">
        <CardContent className="p-5 space-y-6">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2">
            <div>
              <h2 className="text-base font-bold text-foreground flex items-center gap-2">
                <LandmarkIcon className="h-5 w-5 text-primary" />
                Receiving Payment Accounts (Ethiopia &amp; International)
              </h2>
              <p className="text-xs text-muted-foreground mt-0.5">
                Configure Ethiopian accounts (Telebirr / CBE with Links.et auto-verification) and International payment methods with logos. Only configured methods appear in mobile checkout.
              </p>
            </div>
            <Button
              type="button"
              size="sm"
              variant="outline"
              onClick={() => openAccountDialog("INTERNATIONAL")}
              className="gap-1.5 shrink-0"
            >
              <PlusIcon className="h-4 w-4" />
              Add International Account
            </Button>
          </div>

          {/* Ethiopia Section */}
          <div className="space-y-3">
            <div className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
              Ethiopia Receiving Accounts (ETB · Auto-verified via Links.et)
            </div>
            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
              {[
                {
                  key: "TELEBIRR" as const,
                  title: "Telebirr Account",
                  number: telebirrAccount.trim(),
                  holder: telebirrAccountName.trim(),
                  logoUrl: telebirrLogoUrl.trim(),
                  accentClass: "text-blue-600 dark:text-blue-400",
                  badgeBgClass: "bg-blue-500/10 text-blue-600 dark:text-blue-400",
                  icon: SmartphoneIcon,
                  addLabel: "Add Telebirr Account",
                  emptyLabel: "No Telebirr receiving account added yet.",
                },
                {
                  key: "CBE_BIRR" as const,
                  title: "Commercial Bank of Ethiopia (CBE)",
                  number: cbeAccount.trim(),
                  holder: cbeAccountName.trim(),
                  logoUrl: cbeLogoUrl.trim(),
                  accentClass: "text-purple-600 dark:text-purple-400",
                  badgeBgClass: "bg-purple-500/10 text-purple-600 dark:text-purple-400",
                  icon: LandmarkIcon,
                  addLabel: "Add CBE Account",
                  emptyLabel: "No CBE receiving account added yet.",
                },
              ].map((acc) => {
                const Icon = acc.icon;
                if (!acc.number) {
                  return (
                    <div
                      key={acc.key}
                      onClick={() => openAccountDialog(acc.key)}
                      role="button"
                      tabIndex={0}
                      onKeyDown={(e) => {
                        if (e.key === "Enter" || e.key === " ") openAccountDialog(acc.key);
                      }}
                      className="rounded-xl border-2 border-dashed border-border/80 bg-muted/15 hover:bg-muted/30 hover:border-primary/50 transition-colors p-5 flex flex-col items-center justify-center text-center gap-2.5 cursor-pointer min-h-[154px]"
                    >
                      <div className={`h-10 w-10 rounded-full flex items-center justify-center ${acc.badgeBgClass}`}>
                        <Icon className="h-5 w-5" />
                      </div>
                      <div>
                        <p className="text-sm font-semibold text-foreground">{acc.title}</p>
                        <p className="text-xs text-muted-foreground mt-0.5">{acc.emptyLabel}</p>
                      </div>
                      <Button
                        type="button"
                        size="sm"
                        variant="outline"
                        className="gap-1.5 mt-1"
                        onClick={(e) => {
                          e.stopPropagation();
                          openAccountDialog(acc.key);
                        }}
                      >
                        <PlusIcon className="h-4 w-4" />
                        {acc.addLabel}
                      </Button>
                    </div>
                  );
                }

                return (
                  <div
                    key={acc.key}
                    className="rounded-xl border border-border/80 bg-card p-5 flex flex-col justify-between gap-4 shadow-xs min-h-[154px]"
                  >
                    <div className="flex items-start justify-between gap-3">
                      <div className="flex items-center gap-2.5">
                        {acc.logoUrl ? (
                          <img
                            src={acc.logoUrl}
                            alt={acc.title}
                            className="h-9 w-9 rounded-xl object-cover border border-border"
                          />
                        ) : (
                          <div className={`h-9 w-9 rounded-xl flex items-center justify-center ${acc.badgeBgClass}`}>
                            <Icon className="h-4.5 w-4.5" />
                          </div>
                        )}
                        <div>
                          <p className={`text-sm font-bold ${acc.accentClass}`}>{acc.title}</p>
                          <Badge
                            variant="outline"
                            className="mt-0.5 text-[10px] bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 border-emerald-500/30"
                          >
                            Active
                          </Badge>
                        </div>
                      </div>
                      <Button
                        type="button"
                        variant="ghost"
                        size="icon"
                        onClick={() => openAccountDialog(acc.key)}
                        title={`Edit ${acc.title}`}
                        aria-label={`Edit ${acc.title}`}
                        className="h-8 w-8 rounded-lg text-muted-foreground hover:text-foreground hover:bg-muted"
                      >
                        <PencilIcon className="h-4 w-4" />
                      </Button>
                    </div>

                    <div className="rounded-lg bg-muted/40 border border-border/50 px-3.5 py-2.5">
                      <p className="text-[11px] uppercase tracking-wider font-semibold text-muted-foreground">
                        Account Number
                      </p>
                      <p className="text-lg font-mono font-bold tracking-wide text-foreground select-all mt-0.5">
                        {acc.number}
                      </p>
                      <p className="text-xs text-muted-foreground mt-1">
                        Account Holder:{" "}
                        <span className="font-semibold text-foreground">
                          {acc.holder || "Not specified"}
                        </span>
                      </p>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>

          {/* International Section */}
          <div className="space-y-3 pt-2 border-t border-border/60">
            <div className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
              International Receiving Accounts (USD · Manual Screenshot Verification)
            </div>
            {internationalAccounts.length === 0 ? (
              <div
                onClick={() => openAccountDialog("INTERNATIONAL")}
                role="button"
                tabIndex={0}
                onKeyDown={(e) => {
                  if (e.key === "Enter" || e.key === " ") openAccountDialog("INTERNATIONAL");
                }}
                className="rounded-xl border-2 border-dashed border-border/80 bg-muted/15 hover:bg-muted/30 hover:border-primary/50 transition-colors p-5 flex flex-col items-center justify-center text-center gap-2.5 cursor-pointer min-h-[130px]"
              >
                <div className="h-10 w-10 rounded-full bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 flex items-center justify-center">
                  <GlobeIcon className="h-5 w-5" />
                </div>
                <div>
                  <p className="text-sm font-semibold text-foreground">
                    International Payment Method
                  </p>
                  <p className="text-xs text-muted-foreground mt-0.5">
                    No international receiving account added yet. Add a bank, Wise, PayPal, or remittance option with a logo.
                  </p>
                </div>
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  className="gap-1.5 mt-1"
                  onClick={(e) => {
                    e.stopPropagation();
                    openAccountDialog("INTERNATIONAL");
                  }}
                >
                  <PlusIcon className="h-4 w-4" />
                  Add International Account
                </Button>
              </div>
            ) : (
              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                {internationalAccounts.map((intl) => (
                  <div
                    key={intl.id}
                    className="rounded-xl border border-border/80 bg-card p-5 flex flex-col justify-between gap-4 shadow-xs min-h-[154px]"
                  >
                    <div className="flex items-start justify-between gap-3">
                      <div className="flex items-center gap-2.5">
                        {intl.logoUrl ? (
                          <img
                            src={intl.logoUrl}
                            alt={intl.name}
                            className="h-9 w-9 rounded-xl object-cover border border-border"
                          />
                        ) : (
                          <div className="h-9 w-9 rounded-xl bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 flex items-center justify-center">
                            <GlobeIcon className="h-4.5 w-4.5" />
                          </div>
                        )}
                        <div>
                          <p className="text-sm font-bold text-emerald-600 dark:text-emerald-400">
                            {intl.name}
                          </p>
                          <Badge
                            variant="outline"
                            className="mt-0.5 text-[10px] bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 border-emerald-500/30"
                          >
                            International
                          </Badge>
                        </div>
                      </div>
                      <div className="flex items-center gap-1">
                        <Button
                          type="button"
                          variant="ghost"
                          size="icon"
                          onClick={() => openAccountDialog("INTERNATIONAL", intl)}
                          title={`Edit ${intl.name}`}
                          className="h-8 w-8 rounded-lg text-muted-foreground hover:text-foreground hover:bg-muted"
                        >
                          <PencilIcon className="h-4 w-4" />
                        </Button>
                        <Button
                          type="button"
                          variant="ghost"
                          size="icon"
                          onClick={() => handleDeleteInternationalAccount(intl.id)}
                          disabled={isSavingAccounts}
                          title={`Delete ${intl.name}`}
                          className="h-8 w-8 rounded-lg text-muted-foreground hover:text-destructive hover:bg-destructive/10"
                        >
                          <Trash2Icon className="h-4 w-4" />
                        </Button>
                      </div>
                    </div>

                    <div className="rounded-lg bg-muted/40 border border-border/50 px-3.5 py-2.5">
                      <p className="text-[11px] uppercase tracking-wider font-semibold text-muted-foreground">
                        Account / Payment ID
                      </p>
                      <p className="text-base font-mono font-bold tracking-wide text-foreground select-all mt-0.5">
                        {intl.accountNumber}
                      </p>
                      <p className="text-xs text-muted-foreground mt-1">
                        Account Holder:{" "}
                        <span className="font-semibold text-foreground">
                          {intl.accountName || "Not specified"}
                        </span>
                      </p>
                      {intl.instructions && (
                        <p className="text-[11px] text-muted-foreground mt-1 line-clamp-2">
                          {intl.instructions}
                        </p>
                      )}
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        </CardContent>
      </Card>

      {/* Plans Table */}
      <Card className="border-border/60 shadow-sm">
        <CardContent className="p-0">
          <Table>
            <TableHeader>
              <TableRow className="bg-muted/30">
                <TableHead className="font-semibold">Plan Details</TableHead>
                <TableHead className="font-semibold">Billing Interval</TableHead>
                <TableHead className="font-semibold">Local Price (Birr / Telebirr &amp; CBE)</TableHead>
                <TableHead className="font-semibold">USD Reference</TableHead>
                <TableHead className="font-semibold">Limits & Trial</TableHead>
                <TableHead className="font-semibold">Status</TableHead>
                <TableHead className="text-right font-semibold">Actions</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {isLoading ? (
                <TableRow>
                  <TableCell colSpan={7} className="h-32 text-center text-muted-foreground">
                    <div className="flex flex-col items-center justify-center gap-2">
                      <Loader2Icon className="h-6 w-6 animate-spin text-primary" />
                      <span>Loading subscription plans...</span>
                    </div>
                  </TableCell>
                </TableRow>
              ) : plans.length === 0 ? (
                <TableRow>
                  <TableCell colSpan={7} className="h-32 text-center text-muted-foreground">
                    No subscription plans configured in the database.
                  </TableCell>
                </TableRow>
              ) : (
                plans.map((plan) => (
                  <TableRow key={plan.id} className="hover:bg-muted/40 transition-colors">
                    <TableCell>
                      <div>
                        <div className="font-semibold text-foreground flex items-center gap-2">
                          {plan.name}
                          {plan.slug === "premium-monthly" && (
                            <Badge variant="outline" className="text-[10px] bg-primary/10 text-primary border-primary/20">
                              Default
                            </Badge>
                          )}
                        </div>
                        <div className="text-xs text-muted-foreground mt-0.5 line-clamp-1">
                          {plan.description || `Slug: ${plan.slug}`}
                        </div>
                      </div>
                    </TableCell>
                    <TableCell>
                      <Badge
                        variant="secondary"
                        className={
                          plan.interval === "MONTHLY"
                            ? "bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 border-emerald-500/20"
                            : plan.interval === "QUARTERLY"
                            ? "bg-blue-500/10 text-blue-600 dark:text-blue-400 border-blue-500/20"
                            : "bg-purple-500/10 text-purple-600 dark:text-purple-400 border-purple-500/20"
                        }
                      >
                        {plan.interval}
                      </Badge>
                    </TableCell>
                    <TableCell>
                      <div className="flex items-center gap-1.5 font-bold text-base text-foreground">
                        <span className="text-xs font-normal text-muted-foreground">ETB</span>
                        <span>{plan.priceEtb}</span>
                        <span className="text-xs font-normal text-muted-foreground">ብር</span>
                      </div>
                    </TableCell>
                    <TableCell>
                      <div className="flex items-center gap-1 font-bold text-base text-foreground">
                        <span className="text-xs font-normal text-muted-foreground">$</span>
                        <span>{plan.priceUsd !== null && plan.priceUsd !== undefined ? plan.priceUsd : "1.99"}</span>
                        <span className="text-xs font-normal text-muted-foreground">USD</span>
                      </div>
                    </TableCell>
                    <TableCell>
                      <div className="text-xs space-y-0.5 text-muted-foreground">
                        <div className="flex items-center gap-1">
                          <UsersIcon className="h-3 w-3 text-muted-foreground/70" />
                          <span>Max {plan.maxChildren} Child Profiles</span>
                        </div>
                        <div className="flex items-center gap-1">
                          <SmartphoneIcon className="h-3 w-3 text-muted-foreground/70" />
                          <span>Max {plan.maxDevices} Devices</span>
                        </div>
                        {plan.trialDays > 0 && (
                          <div className="text-primary font-medium">
                            {plan.trialDays} Days Free Trial
                          </div>
                        )}
                      </div>
                    </TableCell>
                    <TableCell>
                      <Badge
                        variant="outline"
                        className={
                          plan.isActive
                            ? "bg-emerald-500/15 text-emerald-600 border-emerald-500/30 font-medium"
                            : "bg-muted text-muted-foreground border-border"
                        }
                      >
                        {plan.isActive ? "Active" : "Inactive"}
                      </Badge>
                    </TableCell>
                    <TableCell className="text-right">
                      <Button
                        variant="outline"
                        size="sm"
                        onClick={() => handleOpenEdit(plan)}
                        className="gap-1.5 font-medium"
                      >
                        <PencilIcon className="h-3.5 w-3.5" />
                        Edit Pricing
                      </Button>
                    </TableCell>
                  </TableRow>
                ))
              )}
            </TableBody>
          </Table>
        </CardContent>
      </Card>

      {/* Uploaded Payment Screenshots */}
      <Card className="border-border/60 shadow-sm">
        <CardContent className="p-5 space-y-4">
          <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-3">
            <div>
              <h2 className="text-base font-bold text-foreground flex items-center gap-2">
                <ImageIcon className="h-5 w-5 text-primary" />
                Uploaded Payment Screenshots
                <Badge variant="secondary" className="text-xs font-bold">
                  {receipts.length}
                </Badge>
              </h2>
              <p className="text-xs text-muted-foreground mt-0.5">
                Inspect all Telebirr and CBE receipt screenshots uploaded by parents alongside Links.et verification outcomes.
              </p>
            </div>

            <div className="flex flex-wrap items-center gap-2">
              <div className="inline-flex rounded-lg border border-border bg-muted/30 p-0.5">
                {["ALL", "PENDING", "COMPLETED", "FAILED"].map((statusKey) => (
                  <button
                    key={statusKey}
                    type="button"
                    onClick={() => setReceiptStatusFilter(statusKey)}
                    className={`px-2.5 py-1 text-xs font-semibold rounded-md transition-colors ${
                      receiptStatusFilter === statusKey
                        ? "bg-background text-foreground shadow-xs"
                        : "text-muted-foreground hover:text-foreground"
                    }`}
                  >
                    {statusKey === "ALL"
                      ? "All Status"
                      : statusKey === "PENDING"
                        ? "Pending"
                        : statusKey === "COMPLETED"
                          ? "Verified"
                          : "Failed"}
                  </button>
                ))}
              </div>

              <div className="inline-flex rounded-lg border border-border bg-muted/30 p-0.5">
                {[
                  { key: "ALL", label: "All Methods" },
                  { key: "TELEBIRR", label: "Telebirr" },
                  { key: "CBE_BIRR", label: "CBE" },
                  { key: "INTERNATIONAL", label: "International" },
                ].map((opt) => (
                  <button
                    key={opt.key}
                    type="button"
                    onClick={() => setReceiptProviderFilter(opt.key)}
                    className={`px-2.5 py-1 text-xs font-semibold rounded-md transition-colors ${
                      receiptProviderFilter === opt.key
                        ? "bg-background text-foreground shadow-xs"
                        : "text-muted-foreground hover:text-foreground"
                    }`}
                  >
                    {opt.label}
                  </button>
                ))}
              </div>
            </div>
          </div>

          <div className="rounded-xl border border-border/60 overflow-hidden">
            <Table>
              <TableHeader>
                <TableRow className="bg-muted/30">
                  <TableHead className="font-semibold w-[90px]">Screenshot</TableHead>
                  <TableHead className="font-semibold">Parent</TableHead>
                  <TableHead className="font-semibold">Method &amp; Plan</TableHead>
                  <TableHead className="font-semibold">Reference / Bank Ref</TableHead>
                  <TableHead className="font-semibold">Status</TableHead>
                  <TableHead className="font-semibold">Uploaded</TableHead>
                  <TableHead className="text-right font-semibold">Inspect</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {isLoadingReceipts ? (
                  <TableRow>
                    <TableCell colSpan={7} className="h-28 text-center text-muted-foreground">
                      <div className="flex items-center justify-center gap-2">
                        <Loader2Icon className="h-4 w-4 animate-spin text-primary" />
                        <span className="text-sm">Loading uploaded payment receipts...</span>
                      </div>
                    </TableCell>
                  </TableRow>
                ) : receipts.length === 0 ? (
                  <TableRow>
                    <TableCell colSpan={7} className="h-28 text-center text-muted-foreground text-sm">
                      No uploaded payment screenshots found for this filter yet.
                    </TableCell>
                  </TableRow>
                ) : (
                  receipts.map((item) => (
                    <TableRow key={item.id} className="hover:bg-muted/30 transition-colors">
                      <TableCell>
                        <button
                          type="button"
                          onClick={() => setSelectedReceipt(item)}
                          className="group relative h-20 w-16 overflow-hidden rounded-lg border border-border bg-muted block"
                        >
                          <img
                            src={item.receiptImageUrl || ""}
                            alt={`Receipt ${item.reference}`}
                            className="h-full w-full object-cover group-hover:scale-105 transition-transform"
                          />
                        </button>
                      </TableCell>
                      <TableCell>
                        <div className="text-sm font-semibold text-foreground">{item.parentName}</div>
                        <div className="text-xs text-muted-foreground">
                          {item.parentPhone || item.parentEmail || "--"}
                        </div>
                      </TableCell>
                      <TableCell>
                        <div className="flex items-center gap-2">
                          <Badge
                            variant="secondary"
                            className={
                              item.provider === "TELEBIRR"
                                ? "bg-blue-500/10 text-blue-600 dark:text-blue-400"
                                : item.provider === "INTERNATIONAL"
                                  ? "bg-emerald-500/10 text-emerald-600 dark:text-emerald-400"
                                  : "bg-purple-500/10 text-purple-600 dark:text-purple-400"
                            }
                          >
                            {item.methodName ||
                              (item.provider === "CBE_BIRR"
                                ? "CBE"
                                : item.provider === "INTERNATIONAL"
                                  ? "International"
                                  : "Telebirr")}
                          </Badge>
                          <span className="text-sm font-bold text-foreground">
                            {item.amount} {item.currency}
                          </span>
                        </div>
                        <div className="text-xs text-muted-foreground mt-0.5">
                          {item.planName || item.planInterval || "Subscription"}
                        </div>
                      </TableCell>
                      <TableCell>
                        <div className="font-mono text-xs text-foreground">{item.reference}</div>
                        {item.providerTxnId && item.providerTxnId !== item.reference && (
                          <div className="font-mono text-[11px] text-muted-foreground mt-0.5">
                            Bank: {item.providerTxnId}
                          </div>
                        )}
                      </TableCell>
                      <TableCell>
                        {item.status === "COMPLETED" ? (
                          <Badge
                            variant="outline"
                            className="bg-emerald-500/15 text-emerald-600 dark:text-emerald-400 border-emerald-500/30"
                          >
                            Verified
                          </Badge>
                        ) : item.status === "FAILED" ? (
                          <div className="space-y-1">
                            <Badge
                              variant="outline"
                              className="bg-red-500/15 text-red-600 dark:text-red-400 border-red-500/30"
                            >
                              Failed
                            </Badge>
                            {item.failureReason && (
                              <p className="text-[11px] text-red-500 line-clamp-1 max-w-[200px]" title={item.failureReason}>
                                {item.failureReason}
                              </p>
                            )}
                          </div>
                        ) : item.status === "PENDING" ? (
                          <Badge
                            variant="outline"
                            className="bg-amber-500/15 text-amber-600 dark:text-amber-400 border-amber-500/30"
                          >
                            Pending Review
                          </Badge>
                        ) : (
                          <Badge variant="outline">{item.status}</Badge>
                        )}
                      </TableCell>
                      <TableCell className="text-xs text-muted-foreground whitespace-nowrap">
                        {new Date(item.createdAt).toLocaleString()}
                      </TableCell>
                      <TableCell className="text-right">
                        <div className="inline-flex items-center gap-1.5 justify-end">
                          {item.status !== "COMPLETED" && (
                            <Button
                              type="button"
                              size="sm"
                              disabled={reviewingReceiptId === item.id}
                              onClick={() => handleApproveReceipt(item)}
                              className="gap-1 bg-emerald-600 hover:bg-emerald-700 text-white"
                            >
                              <CheckIcon className="h-3.5 w-3.5" />
                              Approve
                            </Button>
                          )}
                          {item.status === "PENDING" && (
                            <Button
                              type="button"
                              variant="outline"
                              size="sm"
                              disabled={reviewingReceiptId === item.id}
                              onClick={() => handleRejectReceipt(item)}
                              className="gap-1 text-red-600 border-red-500/30 hover:bg-red-500/10"
                            >
                              <XCircleIcon className="h-3.5 w-3.5" />
                              Reject
                            </Button>
                          )}
                          <Button
                            type="button"
                            variant="outline"
                            size="sm"
                            onClick={() => setSelectedReceipt(item)}
                            className="gap-1.5"
                          >
                            <EyeIcon className="h-3.5 w-3.5" />
                            View
                          </Button>
                        </div>
                      </TableCell>
                    </TableRow>
                  ))
                )}
              </TableBody>
            </Table>
          </div>
        </CardContent>
      </Card>

      {/* Add / Edit Receiving Account Modal */}
      <Dialog
        open={editingAccountProvider !== null}
        onOpenChange={(open) => {
          if (!open) setEditingAccountProvider(null);
        }}
      >
        <DialogContent className="sm:max-w-[460px]">
          <DialogHeader>
            <DialogTitle className="flex items-center gap-2">
              {editingAccountProvider === "TELEBIRR" ? (
                <SmartphoneIcon className="h-5 w-5 text-blue-600" />
              ) : editingAccountProvider === "INTERNATIONAL" ? (
                <GlobeIcon className="h-5 w-5 text-emerald-600" />
              ) : (
                <LandmarkIcon className="h-5 w-5 text-purple-600" />
              )}
              {editingAccountProvider === "TELEBIRR"
                ? telebirrAccount.trim()
                  ? "Edit Telebirr Account"
                  : "Add Telebirr Account"
                : editingAccountProvider === "CBE_BIRR"
                  ? cbeAccount.trim()
                    ? "Edit CBE Account"
                    : "Add CBE Account"
                  : editingIntlId
                    ? "Edit International Account"
                    : "Add International Account"}
            </DialogTitle>
            <DialogDescription>
              {editingAccountProvider === "INTERNATIONAL"
                ? "Configure an international receiving account and upload a logo shown to diaspora/international parents."
                : "Configure the Ethiopian receiving account and optional custom logo verified automatically via Links.et."}
            </DialogDescription>
          </DialogHeader>

          <form onSubmit={handleSavePaymentAccountModal} className="space-y-4 py-1">
            {editingAccountProvider === "INTERNATIONAL" && (
              <div className="space-y-1.5">
                <Label htmlFor="modal-method-name">Payment Method Name</Label>
                <Input
                  id="modal-method-name"
                  value={draftMethodName}
                  onChange={(e) => setDraftMethodName(e.target.value)}
                  placeholder="Enter payment method (e.g. PayPal, Wise, Bank Wire)"
                  required
                />
              </div>
            )}

            <div className="space-y-1.5">
              <Label htmlFor="modal-account-number">
                {editingAccountProvider === "TELEBIRR"
                  ? "Telebirr Phone / Account Number"
                  : editingAccountProvider === "CBE_BIRR"
                    ? "CBE Account Number"
                    : "Account Number / Payment ID / Email"}
              </Label>
              <Input
                id="modal-account-number"
                value={draftAccountNumber}
                onChange={(e) => setDraftAccountNumber(e.target.value)}
                placeholder={
                  editingAccountProvider === "TELEBIRR"
                    ? "Enter Telebirr number"
                    : editingAccountProvider === "CBE_BIRR"
                      ? "Enter CBE account number"
                      : "Enter receiving account number or email"
                }
                required
              />
            </div>

            <div className="space-y-1.5">
              <Label htmlFor="modal-account-name">Account Holder Name</Label>
              <Input
                id="modal-account-name"
                value={draftAccountName}
                onChange={(e) => setDraftAccountName(e.target.value)}
                placeholder="Enter account holder name"
              />
            </div>

            {editingAccountProvider === "INTERNATIONAL" && (
              <div className="space-y-1.5">
                <Label htmlFor="modal-instructions">Payment Instructions (Optional)</Label>
                <Input
                  id="modal-instructions"
                  value={draftInstructions}
                  onChange={(e) => setDraftInstructions(e.target.value)}
                  placeholder="Optional transfer notes or SWIFT / routing info"
                />
              </div>
            )}

            {/* Logo Upload */}
            <div className="space-y-1.5">
              <Label>Payment Method Logo</Label>
              <div className="flex items-center gap-3 rounded-xl border border-border/80 bg-muted/20 p-3">
                {draftLogoUrl ? (
                  <img
                    src={draftLogoUrl}
                    alt="Payment logo preview"
                    className="h-11 w-11 rounded-lg object-cover border border-border shrink-0"
                  />
                ) : (
                  <div className="h-11 w-11 rounded-lg border border-dashed border-border flex items-center justify-center text-muted-foreground shrink-0">
                    <ImageIcon className="h-4 w-4" />
                  </div>
                )}
                <div className="flex-1 min-w-0">
                  <label className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-border bg-background hover:bg-muted text-xs font-semibold cursor-pointer">
                    <UploadIcon className="h-3.5 w-3.5" />
                    {draftLogoUrl ? "Change Logo" : "Upload Logo"}
                    <input
                      type="file"
                      accept="image/*"
                      onChange={handleLogoFileChange}
                      className="hidden"
                    />
                  </label>
                  {draftLogoUrl && (
                    <button
                      type="button"
                      onClick={() => setDraftLogoUrl("")}
                      className="ml-2 text-xs text-muted-foreground hover:text-destructive"
                    >
                      Remove
                    </button>
                  )}
                </div>
              </div>
            </div>

            <DialogFooter className="pt-2">
              <Button
                type="button"
                variant="outline"
                onClick={() => setEditingAccountProvider(null)}
                disabled={isSavingAccounts}
              >
                Cancel
              </Button>
              <Button type="submit" disabled={isSavingAccounts} className="gap-1.5">
                {isSavingAccounts ? (
                  <>
                    <Loader2Icon className="h-4 w-4 animate-spin" />
                    Saving...
                  </>
                ) : (
                  <>
                    <SaveIcon className="h-4 w-4" />
                    Save Account
                  </>
                )}
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      {/* Receipt Screenshot Lightbox Modal */}
      <Dialog
        open={selectedReceipt !== null}
        onOpenChange={(open) => {
          if (!open) setSelectedReceipt(null);
        }}
      >
        <DialogContent className="sm:max-w-[680px]">
          <DialogHeader>
            <DialogTitle className="flex items-center gap-2">
              <ImageIcon className="h-5 w-5 text-primary" />
              Payment Receipt Details
            </DialogTitle>
            <DialogDescription>
              Uploaded screenshot and Links.et verification metadata.
            </DialogDescription>
          </DialogHeader>

          {selectedReceipt && (
            <div className="space-y-4">
              {selectedReceipt.receiptImageUrl ? (
                <div className="rounded-xl border border-border bg-black/90 overflow-hidden flex items-center justify-center max-h-[420px]">
                  <img
                    src={selectedReceipt.receiptImageUrl}
                    alt={`Receipt ${selectedReceipt.reference}`}
                    className="max-h-[420px] w-auto object-contain"
                  />
                </div>
              ) : (
                <div className="rounded-xl border border-dashed border-border bg-muted/30 p-8 text-center text-sm text-muted-foreground">
                  No screenshot image was archived for this transaction.
                </div>
              )}

              <div className="grid grid-cols-2 sm:grid-cols-3 gap-3 rounded-xl border border-border/70 bg-muted/20 p-3.5 text-xs">
                <div>
                  <span className="text-muted-foreground block">Parent</span>
                  <span className="font-semibold text-foreground">{selectedReceipt.parentName}</span>
                </div>
                <div>
                  <span className="text-muted-foreground block">Contact</span>
                  <span className="font-semibold text-foreground">
                    {selectedReceipt.parentPhone || selectedReceipt.parentEmail || "--"}
                  </span>
                </div>
                <div>
                  <span className="text-muted-foreground block">Provider &amp; Amount</span>
                  <span className="font-semibold text-foreground">
                    {selectedReceipt.provider === "CBE_BIRR" ? "CBE" : "Telebirr"} · {selectedReceipt.amount}{" "}
                    {selectedReceipt.currency}
                  </span>
                </div>
                <div>
                  <span className="text-muted-foreground block">Reference</span>
                  <span className="font-mono font-semibold text-foreground">{selectedReceipt.reference}</span>
                </div>
                <div>
                  <span className="text-muted-foreground block">Bank Ref</span>
                  <span className="font-mono font-semibold text-foreground">
                    {selectedReceipt.providerTxnId || "--"}
                  </span>
                </div>
                <div>
                  <span className="text-muted-foreground block">Status</span>
                  <span className="font-semibold text-foreground">{selectedReceipt.status}</span>
                </div>
              </div>

              {selectedReceipt.failureReason && (
                <div className="rounded-xl border border-red-500/30 bg-red-500/10 p-3 text-xs text-red-600 dark:text-red-400 flex items-start gap-2">
                  <XCircleIcon className="h-4 w-4 shrink-0 mt-0.5" />
                  <span>{selectedReceipt.failureReason}</span>
                </div>
              )}
            </div>
          )}
        </DialogContent>
      </Dialog>

      {/* Edit Pricing Modal */}
      <Dialog open={isDialogOpen} onOpenChange={setIsDialogOpen}>
        <DialogContent className="sm:max-w-[500px]">
          <DialogHeader>
            <DialogTitle className="flex items-center gap-2">
              <PencilIcon className="h-5 w-5 text-primary" />
              Edit Plan Pricing & Details
            </DialogTitle>
            <DialogDescription>
              Update the subscription charges in Ethiopian Birr and US Dollars. Changes take effect on mobile and web immediately.
            </DialogDescription>
          </DialogHeader>

          {editingPlan && (
            <form onSubmit={handleSubmit} className="space-y-4 py-2">
              <div className="space-y-1.5">
                <Label htmlFor="plan-name">Plan Display Name</Label>
                <Input
                  id="plan-name"
                  value={name}
                  onChange={(e) => setName(e.target.value)}
                  placeholder="e.g. Premium Monthly"
                  required
                />
              </div>

              <div className="grid grid-cols-2 gap-4">
                <div className="space-y-1.5">
                  <Label htmlFor="price-etb" className="flex items-center gap-1 font-semibold text-emerald-600 dark:text-emerald-400">
                    <CoinsIcon className="h-4 w-4" />
                    Price in Birr (ETB)
                  </Label>
                  <div className="relative">
                    <Input
                      id="price-etb"
                      type="number"
                      step="1"
                      min="0"
                      value={priceEtb}
                      onChange={(e) => setPriceEtb(e.target.value)}
                      placeholder="99"
                      className="pr-12 font-bold"
                      required
                    />
                    <span className="absolute right-3 top-2.5 text-xs text-muted-foreground font-semibold">
                      ETB
                    </span>
                  </div>
                  <p className="text-[11px] text-muted-foreground">Verified via Telebirr / CBE (Links.et)</p>
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="price-usd" className="flex items-center gap-1 font-semibold text-blue-600 dark:text-blue-400">
                    <DollarSignIcon className="h-4 w-4" />
                    Price in Dollar (USD)
                  </Label>
                  <div className="relative">
                    <Input
                      id="price-usd"
                      type="number"
                      step="0.01"
                      min="0"
                      value={priceUsd}
                      onChange={(e) => setPriceUsd(e.target.value)}
                      placeholder="1.99"
                      className="pr-12 font-bold"
                      required
                    />
                    <span className="absolute right-3 top-2.5 text-xs text-muted-foreground font-semibold">
                      USD
                    </span>
                  </div>
                  <p className="text-[11px] text-muted-foreground">Reference USD equivalent</p>
                </div>
              </div>

              {/* Dynamic Preview Box */}
              <div className="rounded-xl border border-border/80 bg-muted/40 p-3.5 space-y-2">
                <p className="text-xs font-semibold text-foreground flex items-center gap-1.5">
                  <CheckCircle2Icon className="h-4 w-4 text-primary" />
                  Live Mobile Checkout Preview:
                </p>
                <div className="text-xs space-y-1 text-muted-foreground">
                  <p>
                    • Ethiopian parents (Telebirr / CBE): <span className="font-bold text-foreground">{priceEtb || "0"} ETB</span> / {editingPlan.interval.toLowerCase()}
                  </p>
                  {/* Legacy Chapa/Stripe preview disabled
                  <p>
                    • Diaspora / Card parents (Stripe): <span className="font-bold text-foreground">${priceUsd || "0.00"} USD</span> / {editingPlan.interval.toLowerCase()}
                  </p>
                  */}
                </div>
              </div>

              <div className="grid grid-cols-3 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="trial-days" className="text-xs">Free Trial (Days)</Label>
                  <Input
                    id="trial-days"
                    type="number"
                    min="0"
                    value={trialDays}
                    onChange={(e) => setTrialDays(e.target.value)}
                    placeholder="0"
                  />
                </div>
                <div className="space-y-1.5">
                  <Label htmlFor="max-devices" className="text-xs">Max Devices</Label>
                  <Input
                    id="max-devices"
                    type="number"
                    min="1"
                    value={maxDevices}
                    onChange={(e) => setMaxDevices(e.target.value)}
                    placeholder="2"
                  />
                </div>
                <div className="space-y-1.5">
                  <Label htmlFor="max-children" className="text-xs">Max Children</Label>
                  <Input
                    id="max-children"
                    type="number"
                    min="1"
                    value={maxChildren}
                    onChange={(e) => setMaxChildren(e.target.value)}
                    placeholder="4"
                  />
                </div>
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="description" className="text-xs">Description</Label>
                <Input
                  id="description"
                  value={description}
                  onChange={(e) => setDescription(e.target.value)}
                  placeholder="Unlimited access to cartoons & learning content"
                />
              </div>

              <div className="flex items-center gap-2 pt-1">
                <input
                  type="checkbox"
                  id="plan-active"
                  checked={isActive}
                  onChange={(e) => setIsActive(e.target.checked)}
                  className="rounded border-border h-4 w-4 text-primary focus:ring-primary"
                />
                <Label htmlFor="plan-active" className="text-sm font-medium cursor-pointer">
                  Plan is active and visible on mobile paywall
                </Label>
              </div>

              <DialogFooter className="pt-2">
                <Button
                  type="button"
                  variant="outline"
                  onClick={() => setIsDialogOpen(false)}
                  disabled={isSubmitting}
                >
                  Cancel
                </Button>
                <Button type="submit" disabled={isSubmitting} className="gap-2">
                  {isSubmitting ? (
                    <>
                      <Loader2Icon className="h-4 w-4 animate-spin" />
                      Saving...
                    </>
                  ) : (
                    "Save Pricing"
                  )}
                </Button>
              </DialogFooter>
            </form>
          )}
        </DialogContent>
      </Dialog>
    </div>
  );
}
