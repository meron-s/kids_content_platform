"use client";

import React, { useEffect, useState } from "react";
import {
  adminService,
  AdminAvatarItem,
} from "@/services/admin.service";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Badge } from "@/components/ui/badge";
import { SearchInput } from "@/components/search-input";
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
  SparklesIcon,
  PlusIcon,
  PencilIcon,
  Trash2Icon,
  RefreshCwIcon,
  CheckCircle2Icon,
  Loader2Icon,
  SmileIcon,
  ShieldCheckIcon,
  PaletteIcon,
  LanguagesIcon,
} from "lucide-react";

const CATEGORY_COLORS: Record<string, string> = {
  HERO: "bg-emerald-500/15 text-emerald-600 border-emerald-500/30",
  CARTOON: "bg-amber-500/15 text-amber-600 border-amber-500/30",
  ANIMAL: "bg-blue-500/15 text-blue-600 border-blue-500/30",
  CULTURE: "bg-purple-500/15 text-purple-600 border-purple-500/30",
};

const COLOR_PRESETS = [
  { name: "Ethiopian Green", hex: "#2E7D32" },
  { name: "Adwa Gold", hex: "#F9A825" },
  { name: "Imperial Red", hex: "#C62828" },
  { name: "Royal Purple", hex: "#7B1FA2" },
  { name: "Marathon Blue", hex: "#1565C0" },
  { name: "Axum Teal", hex: "#00897B" },
  { name: "Highland Orange", hex: "#EF6C00" },
  { name: "Earth Brown", hex: "#4E342E" },
];

export default function AvatarsPage() {
  const [avatars, setAvatars] = useState<AdminAvatarItem[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [searchQuery, setSearchQuery] = useState("");
  const [selectedCategory, setSelectedCategory] = useState<string>("ALL");

  // Dialog State
  const [isDialogOpen, setIsDialogOpen] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [deletingId, setDeletingId] = useState<string | null>(null);
  const [editingAvatar, setEditingAvatar] = useState<AdminAvatarItem | null>(null);

  // Form State
  const [englishName, setEnglishName] = useState("");
  const [amharicName, setAmharicName] = useState("");
  const [englishTitle, setEnglishTitle] = useState("");
  const [amharicTitle, setAmharicTitle] = useState("");
  const [category, setCategory] = useState<"HERO" | "CARTOON" | "ANIMAL" | "CULTURE">("HERO");
  const [avatarUrl, setAvatarUrl] = useState("");
  const [badgeColor, setBadgeColor] = useState("#2E7D32");
  const [displayOrder, setDisplayOrder] = useState("1");
  const [isActive, setIsActive] = useState(true);
  const [formError, setFormError] = useState<string | null>(null);

  const fetchAvatars = async () => {
    setIsLoading(true);
    try {
      const data = await adminService.getAvatars();
      setAvatars(data);
    } catch {
      // silent catch
    } finally {
      setIsLoading(false);
    }
  };

  useEffect(() => {
    fetchAvatars();
  }, []);

  const handleOpenCreateDialog = () => {
    setEditingAvatar(null);
    setEnglishName("");
    setAmharicName("");
    setEnglishTitle("");
    setAmharicTitle("");
    setCategory("HERO");
    setAvatarUrl("https://api.dicebear.com/7.x/adventurer/png?seed=Hero");
    setBadgeColor("#2E7D32");
    setDisplayOrder((avatars.length + 1).toString());
    setIsActive(true);
    setFormError(null);
    setIsDialogOpen(true);
  };

  const handleOpenEditDialog = (item: AdminAvatarItem) => {
    setEditingAvatar(item);
    setEnglishName(item.englishName);
    setAmharicName(item.amharicName);
    setEnglishTitle(item.englishTitle);
    setAmharicTitle(item.amharicTitle);
    setCategory(item.category);
    setAvatarUrl(item.avatarUrl);
    setBadgeColor(item.badgeColor);
    setDisplayOrder(item.displayOrder.toString());
    setIsActive(item.isActive);
    setFormError(null);
    setIsDialogOpen(true);
  };

  const handleSaveAvatar = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!englishName.trim() || !amharicName.trim()) {
      setFormError("Both English and Amharic names are required");
      return;
    }
    if (!avatarUrl.trim()) {
      setFormError("Avatar Image URL is required");
      return;
    }

    setIsSubmitting(true);
    setFormError(null);
    try {
      const payload = {
        englishName: englishName.trim(),
        amharicName: amharicName.trim(),
        englishTitle: englishTitle.trim() || undefined,
        amharicTitle: amharicTitle.trim() || undefined,
        category,
        avatarUrl: avatarUrl.trim(),
        badgeColor,
        displayOrder: parseInt(displayOrder, 10) || 0,
        isActive,
      };

      if (editingAvatar) {
        await adminService.updateAvatar(editingAvatar.id, payload);
      } else {
        await adminService.createAvatar(payload);
      }
      setIsDialogOpen(false);
      await fetchAvatars();
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : "Failed to save avatar";
      setFormError(msg);
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleDeleteAvatar = async (id: string, name: string) => {
    if (!confirm(`Are you sure you want to delete avatar "${name}"?`)) {
      return;
    }
    setDeletingId(id);
    try {
      await adminService.deleteAvatar(id);
      await fetchAvatars();
    } catch {
      alert("Failed to delete avatar");
    } finally {
      setDeletingId(null);
    }
  };

  // Filtered List
  const filteredAvatars = avatars.filter((av) => {
    if (selectedCategory !== "ALL" && av.category !== selectedCategory) {
      return false;
    }
    const q = searchQuery.trim().toLowerCase();
    if (!q) return true;

    const englishText = [av.englishName, av.englishTitle]
      .filter(Boolean)
      .join(" ")
      .toLowerCase();
    const amharicText = [av.amharicName, av.amharicTitle]
      .filter(Boolean)
      .join(" ");

    return englishText.includes(q) || amharicText.includes(searchQuery.trim());
  });

  const heroCount = avatars.filter((a) => a.category === "HERO").length;
  const activeCount = avatars.filter((a) => a.isActive).length;

  return (
    <div className="space-y-6">
      {/* Top Header */}
      <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h1 className="text-2xl font-black tracking-tight text-foreground flex items-center gap-2">
            <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-primary/20 text-primary border border-primary/30">
              <SparklesIcon className="h-5 w-5" />
            </div>
            Avatar Configuration
          </h1>
          <p className="text-sm text-muted-foreground mt-1">
            Configure Ethiopian heroes, character avatars, and cultural badges for kid profiles.
          </p>
        </div>

        <div className="flex items-center gap-2">
          <Button
            variant="outline"
            size="sm"
            onClick={fetchAvatars}
            disabled={isLoading}
            className="rounded-xl border-border"
          >
            <RefreshCwIcon className={`h-4 w-4 mr-1.5 ${isLoading ? "animate-spin" : ""}`} />
            Refresh
          </Button>
          <Button
            size="sm"
            onClick={handleOpenCreateDialog}
            className="rounded-xl bg-primary text-primary-foreground font-bold hover:bg-primary/90 glow-primary-sm"
          >
            <PlusIcon className="h-4 w-4 mr-1.5" />
            New Avatar
          </Button>
        </div>
      </div>

      {/* Metrics Row */}
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-4">
        <Card className="rounded-2xl border-border/80">
          <CardContent className="p-4 flex items-center gap-3">
            <div className="h-10 w-10 rounded-xl bg-primary/10 text-primary flex items-center justify-center font-bold">
              <SmileIcon className="h-5 w-5" />
            </div>
            <div>
              <div className="text-2xl font-black">{avatars.length}</div>
              <div className="text-xs text-muted-foreground">Total Avatars</div>
            </div>
          </CardContent>
        </Card>

        <Card className="rounded-2xl border-border/80">
          <CardContent className="p-4 flex items-center gap-3">
            <div className="h-10 w-10 rounded-xl bg-emerald-500/10 text-emerald-600 flex items-center justify-center font-bold">
              <ShieldCheckIcon className="h-5 w-5" />
            </div>
            <div>
              <div className="text-2xl font-black text-emerald-600">{heroCount}</div>
              <div className="text-xs text-muted-foreground">Ethiopian Heroes</div>
            </div>
          </CardContent>
        </Card>

        <Card className="rounded-2xl border-border/80">
          <CardContent className="p-4 flex items-center gap-3">
            <div className="h-10 w-10 rounded-xl bg-blue-500/10 text-blue-600 flex items-center justify-center font-bold">
              <SparklesIcon className="h-5 w-5" />
            </div>
            <div>
              <div className="text-2xl font-black text-blue-600">{avatars.length - heroCount}</div>
              <div className="text-xs text-muted-foreground">Cartoon & Fun</div>
            </div>
          </CardContent>
        </Card>

        <Card className="rounded-2xl border-border/80">
          <CardContent className="p-4 flex items-center gap-3">
            <div className="h-10 w-10 rounded-xl bg-amber-500/10 text-amber-600 flex items-center justify-center font-bold">
              <CheckCircle2Icon className="h-5 w-5" />
            </div>
            <div>
              <div className="text-2xl font-black text-amber-600">{activeCount}</div>
              <div className="text-xs text-muted-foreground">Active in Mobile</div>
            </div>
          </CardContent>
        </Card>
      </div>

      {/* Filter and Search Bar */}
      <div className="flex flex-col sm:flex-row gap-3 items-center justify-between">
        <div className="flex items-center gap-2 w-full sm:w-auto">
          <div className="relative w-full sm:w-72">
            <SearchInput
              placeholder="Search by hero name or title..."
              value={searchQuery}
              onValueChange={setSearchQuery}
              containerClassName="w-full sm:w-72"
              className="pl-9 rounded-xl"
            />
          </div>
        </div>

        <div className="flex items-center gap-1.5 overflow-x-auto w-full sm:w-auto pb-1 sm:pb-0">
          {["ALL", "HERO", "CARTOON", "ANIMAL", "CULTURE"].map((cat) => (
            <Button
              key={cat}
              variant={selectedCategory === cat ? "default" : "outline"}
              size="sm"
              onClick={() => setSelectedCategory(cat)}
              className={`rounded-xl text-xs font-bold ${
                selectedCategory === cat
                  ? "bg-primary text-primary-foreground"
                  : "text-muted-foreground border-border"
              }`}
            >
              {cat === "ALL" ? "All Avatars" : cat}
            </Button>
          ))}
        </div>
      </div>

      {/* Avatars Grid */}
      {isLoading ? (
        <div className="flex h-64 items-center justify-center">
          <Loader2Icon className="h-8 w-8 animate-spin text-primary" />
        </div>
      ) : filteredAvatars.length === 0 ? (
        <Card className="rounded-2xl border-border/80 p-12 text-center">
          <div className="h-12 w-12 rounded-2xl bg-secondary flex items-center justify-center mx-auto mb-3 text-muted-foreground">
            <SmileIcon className="h-6 w-6" />
          </div>
          <h3 className="font-bold text-foreground">No avatars match your filter</h3>
          <p className="text-xs text-muted-foreground mt-1">
            Try a different search query or add a new avatar configuration.
          </p>
        </Card>
      ) : (
        <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-4">
          {filteredAvatars.map((av) => {
            const catBadge =
              CATEGORY_COLORS[av.category] || "bg-secondary text-secondary-foreground";

            return (
              <Card
                key={av.id}
                className="rounded-2xl border-border/80 shadow-xs hover:border-primary/50 transition-all overflow-hidden flex flex-col justify-between"
              >
                <CardContent className="p-5 space-y-4">
                  {/* Top Bar: Category badge & Active status */}
                  <div className="flex items-center justify-between">
                    <Badge variant="outline" className={`rounded-lg px-2 py-0.5 text-[10px] font-bold ${catBadge}`}>
                      {av.category}
                    </Badge>
                    <div className="flex items-center gap-1.5">
                      <span className="text-[10px] text-muted-foreground font-mono">#{av.displayOrder}</span>
                      {av.isActive ? (
                        <span className="h-2 w-2 rounded-full bg-emerald-500" title="Active" />
                      ) : (
                        <span className="h-2 w-2 rounded-full bg-zinc-400" title="Inactive" />
                      )}
                    </div>
                  </div>

                  {/* Centered Avatar Image with Color Ring */}
                  <div className="flex flex-col items-center text-center">
                    <div
                      className="relative p-1 rounded-full shadow-sm mb-3"
                      style={{
                        background: `linear-gradient(135deg, ${av.badgeColor}, ${av.badgeColor}88)`,
                      }}
                    >
                      <div className="h-18 w-18 rounded-full overflow-hidden bg-background flex items-center justify-center">
                        <img
                          src={av.avatarUrl}
                          alt={av.englishName}
                          className="h-full w-full object-cover"
                          onError={(e) => {
                            (e.target as HTMLImageElement).src =
                              "https://api.dicebear.com/7.x/adventurer/png?seed=Fallback";
                          }}
                        />
                      </div>
                    </div>

                    {/* Multilingual Titles */}
                    <div className="font-bold text-foreground text-base tracking-tight line-clamp-1">
                      {av.englishName}
                    </div>
                    <div className="text-xs font-semibold text-primary line-clamp-1">
                      {av.amharicName}
                    </div>

                    {av.englishTitle || av.amharicTitle ? (
                      <div className="mt-2 text-[11px] text-muted-foreground bg-muted/40 rounded-lg px-2 py-1 w-full line-clamp-1">
                        {av.englishTitle || av.amharicTitle}
                      </div>
                    ) : null}
                  </div>
                </CardContent>

                {/* Card Actions Footer */}
                <div className="px-5 py-3 border-t border-border/50 bg-muted/20 flex items-center justify-between">
                  <div className="flex items-center gap-1.5">
                    <div
                      className="h-3.5 w-3.5 rounded-full border border-black/10 shrink-0"
                      style={{ backgroundColor: av.badgeColor }}
                      title={av.badgeColor}
                    />
                    <span className="text-[10px] text-muted-foreground font-mono uppercase">{av.badgeColor}</span>
                  </div>

                  <div className="flex items-center gap-1">
                    <Button
                      variant="ghost"
                      size="sm"
                      onClick={() => handleOpenEditDialog(av)}
                      className="h-8 w-8 p-0 text-muted-foreground hover:text-primary hover:bg-primary/10 rounded-lg"
                      title="Edit Avatar"
                    >
                      <PencilIcon className="h-4 w-4" />
                    </Button>
                    <Button
                      variant="ghost"
                      size="sm"
                      onClick={() => handleDeleteAvatar(av.id, av.englishName)}
                      disabled={deletingId === av.id}
                      className="h-8 w-8 p-0 text-muted-foreground hover:text-destructive hover:bg-destructive/10 rounded-lg"
                      title="Delete Avatar"
                    >
                      {deletingId === av.id ? (
                        <Loader2Icon className="h-4 w-4 animate-spin" />
                      ) : (
                        <Trash2Icon className="h-4 w-4" />
                      )}
                    </Button>
                  </div>
                </div>
              </Card>
            );
          })}
        </div>
      )}

      {/* Add / Edit Avatar Modal Dialog */}
      <Dialog open={isDialogOpen} onOpenChange={setIsDialogOpen}>
        <DialogContent className="sm:max-w-[560px] rounded-2xl max-h-[90vh] overflow-y-auto">
          <form onSubmit={handleSaveAvatar}>
            <DialogHeader>
              <DialogTitle className="flex items-center gap-2">
                {editingAvatar ? (
                  <PencilIcon className="h-5 w-5 text-primary" />
                ) : (
                  <SparklesIcon className="h-5 w-5 text-primary" />
                )}
                {editingAvatar ? "Edit Avatar Profile" : "Add Avatar Profile"}
              </DialogTitle>
              <DialogDescription>
                Configure avatar names, Amharic titles, character art, and cultural badge colors.
              </DialogDescription>
            </DialogHeader>

            {formError && (
              <div className="my-3 p-3 rounded-xl bg-destructive/10 border border-destructive/20 text-destructive text-xs font-medium">
                {formError}
              </div>
            )}

            {/* Live Preview Box */}
            <div className="my-4 p-4 rounded-2xl bg-secondary/30 border border-border flex items-center gap-4">
              <div
                className="p-1 rounded-full shrink-0 shadow-sm"
                style={{
                  background: `linear-gradient(135deg, ${badgeColor}, ${badgeColor}88)`,
                }}
              >
                <div className="h-16 w-16 rounded-full overflow-hidden bg-background flex items-center justify-center">
                  <img
                    src={avatarUrl || "https://api.dicebear.com/7.x/adventurer/png?seed=Preview"}
                    alt="Preview"
                    className="h-full w-full object-cover"
                    onError={(e) => {
                      (e.target as HTMLImageElement).src =
                        "https://api.dicebear.com/7.x/adventurer/png?seed=Preview";
                    }}
                  />
                </div>
              </div>
              <div className="space-y-1">
                <div className="flex items-center gap-2">
                  <Badge variant="outline" className={`px-1.5 py-0 text-[10px] font-bold ${CATEGORY_COLORS[category]}`}>
                    {category}
                  </Badge>
                  <span className="text-xs font-mono text-muted-foreground">{badgeColor}</span>
                </div>
                <div className="font-black text-foreground text-base">
                  {englishName || "English Name"}
                </div>
                <div className="text-xs font-bold text-primary">
                  {amharicName || "የአማርኛ ስም"}
                </div>
                <div className="text-[11px] text-muted-foreground">
                  {englishTitle || amharicTitle || "Title or Description"}
                </div>
              </div>
            </div>

            <div className="space-y-4 py-2">
              {/* Names Row */}
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <div className="flex items-center justify-between">
                    <Label htmlFor="av-en-name" className="text-xs font-semibold">English Name</Label>
                    <Badge variant="outline" className="text-[10px] font-bold text-blue-600 bg-blue-500/10">EN</Badge>
                  </div>
                  <Input
                    id="av-en-name"
                    placeholder="e.g. Emperor Menelik II"
                    value={englishName}
                    onChange={(e) => setEnglishName(e.target.value)}
                    className="rounded-xl"
                    required
                  />
                </div>

                <div className="space-y-1.5">
                  <div className="flex items-center justify-between">
                    <Label htmlFor="av-am-name" className="text-xs font-semibold">Amharic Name (ስም)</Label>
                    <Badge variant="outline" className="text-[10px] font-bold text-amber-700 dark:text-amber-400 bg-amber-500/10">አማርኛ</Badge>
                  </div>
                  <Input
                    id="av-am-name"
                    placeholder="ለምሳሌ፡ ዳግማዊ ምኒልክ"
                    value={amharicName}
                    onChange={(e) => setAmharicName(e.target.value)}
                    className="rounded-xl"
                    required
                  />
                </div>
              </div>

              {/* Titles Row */}
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="av-en-title" className="text-xs font-semibold">English Title / Role</Label>
                  <Input
                    id="av-en-title"
                    placeholder="e.g. Victor of Adwa"
                    value={englishTitle}
                    onChange={(e) => setEnglishTitle(e.target.value)}
                    className="rounded-xl"
                  />
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="av-am-title" className="text-xs font-semibold">Amharic Title (ማዕረግ)</Label>
                  <Input
                    id="av-am-title"
                    placeholder="ለምሳሌ፡ የአድዋ ድል መሪ"
                    value={amharicTitle}
                    onChange={(e) => setAmharicTitle(e.target.value)}
                    className="rounded-xl"
                  />
                </div>
              </div>

              {/* Category & Display Order */}
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="av-cat" className="text-xs font-semibold">Category</Label>
                  <select
                    id="av-cat"
                    value={category}
                    onChange={(e) => setCategory(e.target.value as any)}
                    className="w-full h-9 px-3 rounded-xl border border-input bg-background text-sm font-medium focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-ring"
                  >
                    <option value="HERO">Ethiopian Hero</option>
                    <option value="CARTOON">Cartoon Character</option>
                    <option value="ANIMAL">Endemic Animal</option>
                    <option value="CULTURE">Cultural Icon</option>
                  </select>
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="av-order" className="text-xs font-semibold">Display Priority</Label>
                  <Input
                    id="av-order"
                    type="number"
                    min="1"
                    value={displayOrder}
                    onChange={(e) => setDisplayOrder(e.target.value)}
                    className="rounded-xl"
                  />
                </div>
              </div>

              {/* Avatar Image URL */}
              <div className="space-y-1.5">
                <Label htmlFor="av-url" className="text-xs font-semibold">Avatar Image URL</Label>
                <Input
                  id="av-url"
                  placeholder="https://api.dicebear.com/7.x/adventurer/png?seed=..."
                  value={avatarUrl}
                  onChange={(e) => setAvatarUrl(e.target.value)}
                  className="rounded-xl font-mono text-xs"
                  required
                />
                <div className="flex items-center gap-1.5 pt-1 overflow-x-auto">
                  <span className="text-[10px] text-muted-foreground">Presets:</span>
                  {["Menelik", "Taytu", "Tewodros", "LionCub", "Cheetah", "StarKid"].map((seed) => (
                    <button
                      key={seed}
                      type="button"
                      onClick={() =>
                        setAvatarUrl(`https://api.dicebear.com/7.x/adventurer/png?seed=${seed}`)
                      }
                      className="text-[10px] px-2 py-0.5 rounded-md bg-secondary text-secondary-foreground hover:bg-primary/20 hover:text-primary transition-colors"
                    >
                      {seed}
                    </button>
                  ))}
                </div>
              </div>

              {/* Badge Color Preset Selection */}
              <div className="space-y-2">
                <div className="flex items-center justify-between">
                  <Label htmlFor="av-color" className="text-xs font-semibold flex items-center gap-1.5">
                    <PaletteIcon className="h-3.5 w-3.5 text-primary" />
                    Badge Color ({badgeColor})
                  </Label>
                  <input
                    type="color"
                    id="av-color"
                    value={badgeColor}
                    onChange={(e) => setBadgeColor(e.target.value)}
                    className="h-6 w-8 rounded cursor-pointer border border-border"
                  />
                </div>
                <div className="flex items-center gap-2 flex-wrap">
                  {COLOR_PRESETS.map((p) => (
                    <button
                      key={p.hex}
                      type="button"
                      onClick={() => setBadgeColor(p.hex)}
                      className={`h-7 w-7 rounded-full border-2 transition-all ${
                        badgeColor.toLowerCase() === p.hex.toLowerCase()
                          ? "border-primary scale-110 shadow-md ring-2 ring-primary/30"
                          : "border-transparent hover:scale-105"
                      }`}
                      style={{ backgroundColor: p.hex }}
                      title={`${p.name} (${p.hex})`}
                    />
                  ))}
                </div>
              </div>

              {/* Active Toggle */}
              <div className="flex items-center justify-between p-3 rounded-xl bg-secondary/50 border border-border/40">
                <div className="space-y-0.5">
                  <Label htmlFor="av-active" className="text-sm font-bold">Avatar Active Status</Label>
                  <p className="text-xs text-muted-foreground">
                    Active avatars are displayed to parents and kids during child profile creation.
                  </p>
                </div>
                <select
                  id="av-active"
                  value={isActive ? "true" : "false"}
                  onChange={(e) => setIsActive(e.target.value === "true")}
                  className="h-8 px-3 rounded-lg border border-input bg-background text-xs font-bold"
                >
                  <option value="true">Active</option>
                  <option value="false">Inactive</option>
                </select>
              </div>
            </div>

            <DialogFooter className="mt-4">
              <Button
                type="button"
                variant="outline"
                onClick={() => setIsDialogOpen(false)}
                className="rounded-xl"
              >
                Cancel
              </Button>
              <Button
                type="submit"
                disabled={isSubmitting}
                className="rounded-xl bg-primary text-primary-foreground font-bold hover:bg-primary/90"
              >
                {isSubmitting ? (
                  <Loader2Icon className="h-4 w-4 animate-spin mr-1.5" />
                ) : editingAvatar ? (
                  <PencilIcon className="h-4 w-4 mr-1.5" />
                ) : (
                  <PlusIcon className="h-4 w-4 mr-1.5" />
                )}
                {editingAvatar ? "Update Avatar" : "Save Avatar"}
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </div>
  );
}
