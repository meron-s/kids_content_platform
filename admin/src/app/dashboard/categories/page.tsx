"use client";

import React, { useEffect, useState } from "react";
import {
  adminService,
  AdminCategoryListItem,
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
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import {
  FolderTreeIcon,
  PlusIcon,
  PencilIcon,
  Trash2Icon,
  RefreshCwIcon,
  CheckCircle2Icon,
  FolderIcon,
  VideoIcon,
  Loader2Icon,
  LanguagesIcon,
} from "lucide-react";

const AGE_BAND_COLORS: Record<string, string> = {
  TODDLER: "bg-amber-500/15 text-amber-600 border-amber-500/30",
  PRESCHOOL: "bg-emerald-500/15 text-emerald-600 border-emerald-500/30",
  SCHOOL_AGE: "bg-blue-500/15 text-blue-600 border-blue-500/30",
  PRE_TEEN: "bg-purple-500/15 text-purple-600 border-purple-500/30",
};

/**
 * Parses a multilingual string (JSON format {"en": "...", "am": "..."}
 * or legacy parentheses format "ተረቶች (Tales)").
 */
function parseMultilingual(value?: string | null): { en: string; am: string } {
  if (!value) return { en: "", am: "" };
  try {
    if (value.startsWith("{") && value.endsWith("}")) {
      const parsed = JSON.parse(value);
      if (typeof parsed === "object" && parsed !== null) {
        return { en: parsed.en || "", am: parsed.am || "" };
      }
    }
  } catch {
    // not JSON
  }
  const match = value.match(/^(.*?)\s*\((.*?)\)$/);
  if (match) {
    const first = match[1].trim();
    const second = match[2].trim();
    const hasGeez = /[\u1200-\u137F]/.test(first);
    return hasGeez ? { en: second, am: first } : { en: first, am: second };
  }
  const hasGeez = /[\u1200-\u137F]/.test(value);
  return hasGeez ? { en: "", am: value } : { en: value, am: "" };
}

/**
 * Serializes English and Amharic strings into clean JSON if both are present,
 * or returns whichever is present.
 */
function serializeMultilingual(en: string, am: string): string {
  const cleanEn = en.trim();
  const cleanAm = am.trim();
  if (cleanEn && cleanAm) {
    return JSON.stringify({ en: cleanEn, am: cleanAm });
  }
  return cleanEn || cleanAm;
}

export default function CategoriesPage() {
  const [categories, setCategories] = useState<AdminCategoryListItem[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [isDialogOpen, setIsDialogOpen] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [deletingId, setDeletingId] = useState<string | null>(null);

  // Editing state (null = creating, non-null = editing)
  const [editingCategory, setEditingCategory] = useState<AdminCategoryListItem | null>(null);

  // Form State
  const [nameEn, setNameEn] = useState("");
  const [nameAm, setNameAm] = useState("");
  const [slug, setSlug] = useState("");
  const [descEn, setDescEn] = useState("");
  const [descAm, setDescAm] = useState("");
  const [ageEligibility, setAgeEligibility] = useState<
    "TODDLER" | "PRESCHOOL" | "SCHOOL_AGE" | "PRE_TEEN"
  >("PRESCHOOL");
  const [displayOrder, setDisplayOrder] = useState("1");
  const [isActive, setIsActive] = useState(true);
  const [formError, setFormError] = useState<string | null>(null);

  // Search & Filter State
  const [searchQuery, setSearchQuery] = useState("");
  const [selectedAge, setSelectedAge] = useState<string>("ALL");
  const [selectedStatus, setSelectedStatus] = useState<string>("ALL");

  const fetchCategories = async () => {
    setIsLoading(true);
    try {
      const data = await adminService.getCategories();
      setCategories(data);
    } catch {
      // silent catch
    } finally {
      setIsLoading(false);
    }
  };

  useEffect(() => {
    fetchCategories();
  }, []);

  const handleOpenCreateDialog = () => {
    setEditingCategory(null);
    setNameEn("");
    setNameAm("");
    setSlug("");
    setDescEn("");
    setDescAm("");
    setAgeEligibility("PRESCHOOL");
    setDisplayOrder((categories.length + 1).toString());
    setIsActive(true);
    setFormError(null);
    setIsDialogOpen(true);
  };

  const handleOpenEditDialog = (cat: AdminCategoryListItem) => {
    setEditingCategory(cat);
    const parsedName = parseMultilingual(cat.name);
    const parsedDesc = parseMultilingual(cat.description);
    setNameEn(parsedName.en);
    setNameAm(parsedName.am);
    setSlug(cat.slug);
    setDescEn(parsedDesc.en);
    setDescAm(parsedDesc.am);
    setAgeEligibility(cat.ageEligibility);
    setDisplayOrder(cat.displayOrder.toString());
    setIsActive(cat.isActive);
    setFormError(null);
    setIsDialogOpen(true);
  };

  const handleSaveCategory = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!nameEn.trim() && !nameAm.trim()) {
      setFormError("At least one language title (English or Amharic) is required");
      return;
    }

    setIsSubmitting(true);
    setFormError(null);
    try {
      const serializedName = serializeMultilingual(nameEn, nameAm);
      const serializedDesc = serializeMultilingual(descEn, descAm);
      const payload = {
        name: serializedName,
        slug: slug.trim() ? slug.trim() : undefined,
        description: serializedDesc || undefined,
        ageEligibility,
        displayOrder: parseInt(displayOrder, 10) || 0,
        isActive,
      };

      if (editingCategory) {
        await adminService.updateCategory(editingCategory.id, payload);
      } else {
        await adminService.createCategory(payload);
      }
      setIsDialogOpen(false);
      await fetchCategories();
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : "Failed to save category";
      setFormError(msg);
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleDeleteCategory = async (id: string, catName: string) => {
    const parsed = parseMultilingual(catName);
    const displayName = parsed.en || parsed.am || catName;
    if (!confirm(`Are you sure you want to delete category "${displayName}"? Associated videos will be unlinked.`)) {
      return;
    }
    setDeletingId(id);
    try {
      await adminService.deleteCategory(id);
      await fetchCategories();
    } catch {
      alert("Failed to delete category");
    } finally {
      setDeletingId(null);
    }
  };

  const filteredCategories = categories.filter((cat) => {
    if (selectedAge !== "ALL" && cat.ageEligibility !== selectedAge) {
      return false;
    }
    if (selectedStatus === "ACTIVE" && !cat.isActive) return false;
    if (selectedStatus === "INACTIVE" && cat.isActive) return false;

    if (searchQuery.trim()) {
      const q = searchQuery.trim().toLowerCase();
      const nameParsed = parseMultilingual(cat.name);
      const descParsed = parseMultilingual(cat.description);
      const searchableValues = [
        nameParsed.en,
        nameParsed.am,
        cat.name,
        cat.slug,
        descParsed.en,
        descParsed.am,
        cat.description,
      ];

      return searchableValues.some((value) =>
        value ? value.toLowerCase().includes(q) : false,
      );
    }
    return true;
  });

  return (
    <div className="space-y-6">
      {/* Top Header */}
      <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h1 className="text-2xl font-black tracking-tight text-foreground flex items-center gap-2">
            <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-primary/20 text-primary border border-primary/30">
              <FolderTreeIcon className="h-5 w-5" />
            </div>
            Video Categories
          </h1>
          <p className="text-sm text-muted-foreground mt-1">
            Manage kid-safe taxonomy, multilingual titles (English & Amharic), and age restrictions.
          </p>
        </div>

        <div className="flex items-center gap-2">
          <Button
            variant="outline"
            size="sm"
            onClick={fetchCategories}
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
            New Category
          </Button>
        </div>
      </div>

      {/* Search & Filter Controls */}
      <div className="flex flex-col sm:flex-row gap-3 items-center justify-between">
        <div className="relative w-full sm:w-80">
          <SearchInput
            placeholder="Search by category name, slug, or details..."
            value={searchQuery}
            onValueChange={setSearchQuery}
            className="pl-9 rounded-xl text-sm"
          />
        </div>

        <div className="flex items-center gap-2 overflow-x-auto w-full sm:w-auto pb-1 sm:pb-0">
          <div className="flex items-center gap-1 bg-muted/40 p-1 rounded-xl border border-border/50">
            {["ALL", "TODDLER", "PRESCHOOL", "SCHOOL_AGE", "PRE_TEEN"].map((age) => (
              <button
                key={age}
                type="button"
                onClick={() => setSelectedAge(age)}
                className={`px-2.5 py-1 rounded-lg text-xs font-bold transition-all ${
                  selectedAge === age
                    ? "bg-primary text-primary-foreground shadow-xs"
                    : "text-muted-foreground hover:text-foreground"
                }`}
              >
                {age === "ALL" ? "All Ages" : age.replace("_", " ")}
              </button>
            ))}
          </div>

          <div className="flex items-center gap-1 bg-muted/40 p-1 rounded-xl border border-border/50">
            {["ALL", "ACTIVE", "INACTIVE"].map((status) => (
              <button
                key={status}
                type="button"
                onClick={() => setSelectedStatus(status)}
                className={`px-2.5 py-1 rounded-lg text-xs font-bold transition-all ${
                  selectedStatus === status
                    ? "bg-primary text-primary-foreground shadow-xs"
                    : "text-muted-foreground hover:text-foreground"
                }`}
              >
                {status}
              </button>
            ))}
          </div>
        </div>
      </div>

      {/* Main Categories Card */}
      <Card className="rounded-2xl border-border/80 shadow-xs">
        <CardContent className="p-0">
          {isLoading ? (
            <div className="flex h-64 items-center justify-center">
              <Loader2Icon className="h-8 w-8 animate-spin text-primary" />
            </div>
          ) : filteredCategories.length === 0 ? (
            <div className="flex flex-col items-center justify-center py-16 px-4 text-center">
              <div className="h-14 w-14 rounded-2xl bg-secondary flex items-center justify-center mb-3 text-muted-foreground">
                <FolderTreeIcon className="h-7 w-7" />
              </div>
              <h3 className="font-bold text-foreground text-base">
                {categories.length === 0 ? "No categories configured" : "No matching categories"}
              </h3>
              <p className="text-xs text-muted-foreground mt-1 max-w-sm">
                {categories.length === 0
                  ? "Create categories from the admin dashboard to organize kid videos on mobile."
                  : "Try adjusting your search query or age/status filters."}
              </p>
              {categories.length === 0 ? (
                <Button
                  size="sm"
                  onClick={handleOpenCreateDialog}
                  className="mt-4 rounded-xl bg-primary text-primary-foreground font-bold"
                >
                  <PlusIcon className="h-4 w-4 mr-1.5" />
                  Add First Category
                </Button>
              ) : (
                <Button
                  variant="outline"
                  size="sm"
                  onClick={() => {
                    setSearchQuery("");
                    setSelectedAge("ALL");
                    setSelectedStatus("ALL");
                  }}
                  className="mt-4 rounded-xl"
                >
                  Reset Filters
                </Button>
              )}
            </div>
          ) : (
            <Table>
              <TableHeader className="bg-muted/30">
                <TableRow>
                  <TableHead className="w-16 text-center font-bold">Order</TableHead>
                  <TableHead className="font-bold">Multilingual Title</TableHead>
                  <TableHead className="font-bold">Description</TableHead>
                  <TableHead className="font-bold">Slug</TableHead>
                  <TableHead className="font-bold">Age Eligibility</TableHead>
                  <TableHead className="font-bold text-center">Videos</TableHead>
                  <TableHead className="font-bold text-center">Status</TableHead>
                  <TableHead className="text-right font-bold pr-6">Actions</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {filteredCategories.map((cat) => {
                  const ageBadgeClass =
                    AGE_BAND_COLORS[cat.ageEligibility] ||
                    "bg-secondary text-secondary-foreground";
                  const nameParsed = parseMultilingual(cat.name);
                  const descParsed = parseMultilingual(cat.description);

                  return (
                    <TableRow key={cat.id} className="hover:bg-muted/20">
                      <TableCell className="text-center font-bold text-muted-foreground">
                        {cat.displayOrder}
                      </TableCell>
                      <TableCell>
                        <div className="flex items-start gap-3">
                          <div className="flex h-8 w-8 items-center justify-center rounded-lg bg-primary/10 text-primary border border-primary/20 shrink-0 mt-0.5">
                            <FolderIcon className="h-4 w-4" />
                          </div>
                          <div className="space-y-1">
                            {nameParsed.en ? (
                              <div className="flex items-center gap-1.5">
                                <Badge variant="outline" className="px-1 py-0 text-[10px] font-black bg-blue-500/10 text-blue-600 border-blue-500/20">
                                  EN
                                </Badge>
                                <span className="font-bold text-foreground text-sm">{nameParsed.en}</span>
                              </div>
                            ) : null}
                            {nameParsed.am ? (
                              <div className="flex items-center gap-1.5">
                                <Badge variant="outline" className="px-1 py-0 text-[10px] font-black bg-amber-500/10 text-amber-700 dark:text-amber-400 border-amber-500/20">
                                  አማ
                                </Badge>
                                <span className="font-medium text-foreground text-sm">{nameParsed.am}</span>
                              </div>
                            ) : null}
                            {!nameParsed.en && !nameParsed.am && (
                              <div className="font-bold text-foreground text-sm">{cat.name}</div>
                            )}
                          </div>
                        </div>
                      </TableCell>
                      <TableCell className="max-w-xs">
                        <div className="space-y-1 text-xs text-muted-foreground">
                          {descParsed.en && (
                            <div className="line-clamp-1">
                              <span className="font-bold text-blue-600 mr-1 text-[10px]">EN:</span>
                              {descParsed.en}
                            </div>
                          )}
                          {descParsed.am && (
                            <div className="line-clamp-1">
                              <span className="font-bold text-amber-600 mr-1 text-[10px]">አማ:</span>
                              {descParsed.am}
                            </div>
                          )}
                          {!descParsed.en && !descParsed.am && (
                            <span className="text-muted-foreground/60 italic">No description</span>
                          )}
                        </div>
                      </TableCell>
                      <TableCell className="font-mono text-xs text-muted-foreground">
                        {cat.slug}
                      </TableCell>
                      <TableCell>
                        <Badge
                          variant="outline"
                          className={`rounded-lg px-2 py-0.5 text-[11px] font-bold uppercase ${ageBadgeClass}`}
                        >
                          {cat.ageEligibility.replace("_", " ")}
                        </Badge>
                      </TableCell>
                      <TableCell className="text-center">
                        <div className="inline-flex items-center gap-1 text-xs font-semibold px-2 py-0.5 rounded-md bg-secondary text-secondary-foreground">
                          <VideoIcon className="h-3 w-3" />
                          {cat._count?.videos || 0}
                        </div>
                      </TableCell>
                      <TableCell className="text-center">
                        {cat.isActive ? (
                          <Badge
                            variant="outline"
                            className="rounded-lg bg-emerald-500/10 text-emerald-600 border-emerald-500/20 text-[10px] font-bold"
                          >
                            <CheckCircle2Icon className="h-3 w-3 mr-1" />
                            Active
                          </Badge>
                        ) : (
                          <Badge variant="outline" className="text-muted-foreground text-[10px]">
                            Inactive
                          </Badge>
                        )}
                      </TableCell>
                      <TableCell className="text-right pr-6">
                        <div className="flex items-center justify-end gap-1">
                          <Button
                            variant="ghost"
                            size="sm"
                            onClick={() => handleOpenEditDialog(cat)}
                            title="Edit Category"
                            className="h-8 w-8 p-0 text-muted-foreground hover:text-primary hover:bg-primary/10 rounded-lg"
                          >
                            <PencilIcon className="h-4 w-4" />
                          </Button>
                          <Button
                            variant="ghost"
                            size="sm"
                            onClick={() => handleDeleteCategory(cat.id, cat.name)}
                            disabled={deletingId === cat.id}
                            title="Delete Category"
                            className="h-8 w-8 p-0 text-muted-foreground hover:text-destructive hover:bg-destructive/10 rounded-lg"
                          >
                            {deletingId === cat.id ? (
                              <Loader2Icon className="h-4 w-4 animate-spin" />
                            ) : (
                              <Trash2Icon className="h-4 w-4" />
                            )}
                          </Button>
                        </div>
                      </TableCell>
                    </TableRow>
                  );
                })}
              </TableBody>
            </Table>
          )}
        </CardContent>
      </Card>

      {/* Add / Edit Category Modal */}
      <Dialog open={isDialogOpen} onOpenChange={setIsDialogOpen}>
        <DialogContent className="sm:max-w-[540px] rounded-2xl max-h-[90vh] overflow-y-auto">
          <form onSubmit={handleSaveCategory}>
            <DialogHeader>
              <DialogTitle className="flex items-center gap-2">
                {editingCategory ? (
                  <PencilIcon className="h-5 w-5 text-primary" />
                ) : (
                  <FolderTreeIcon className="h-5 w-5 text-primary" />
                )}
                {editingCategory ? "Edit Video Category" : "Add Video Category"}
              </DialogTitle>
              <DialogDescription>
                Configure separate English & Amharic titles and descriptions for kids and parents.
              </DialogDescription>
            </DialogHeader>

            {formError && (
              <div className="my-3 p-3 rounded-xl bg-destructive/10 border border-destructive/20 text-destructive text-xs font-medium">
                {formError}
              </div>
            )}

            <div className="space-y-4 py-4">
              {/* Multilingual Titles */}
              <div className="p-3.5 rounded-xl bg-muted/40 border border-border/60 space-y-3">
                <div className="flex items-center gap-2 text-xs font-bold text-foreground">
                  <LanguagesIcon className="h-4 w-4 text-primary" />
                  Category Title (Separated by Language)
                </div>

                <div className="space-y-1.5">
                  <div className="flex items-center justify-between">
                    <Label htmlFor="cat-name-en" className="text-xs font-semibold">
                      English Title
                    </Label>
                    <Badge variant="outline" className="text-[10px] font-bold text-blue-600 bg-blue-500/10">
                      EN
                    </Badge>
                  </div>
                  <Input
                    id="cat-name-en"
                    placeholder="e.g. Tales, Animation, Music, Education"
                    value={nameEn}
                    onChange={(e) => {
                      setNameEn(e.target.value);
                      if (!editingCategory && !slug) {
                        setSlug(
                          e.target.value
                            .toLowerCase()
                            .replace(/[^a-z0-9]+/g, "-")
                            .replace(/(^-|-$)/g, "")
                        );
                      }
                    }}
                    className="rounded-xl"
                  />
                </div>

                <div className="space-y-1.5">
                  <div className="flex items-center justify-between">
                    <Label htmlFor="cat-name-am" className="text-xs font-semibold">
                      Amharic Title (የአማርኛ ስም)
                    </Label>
                    <Badge variant="outline" className="text-[10px] font-bold text-amber-700 dark:text-amber-400 bg-amber-500/10">
                      አማርኛ
                    </Badge>
                  </div>
                  <Input
                    id="cat-name-am"
                    placeholder="ለምሳሌ፡ ተረቶች፣ አኒሜሽን፣ ሙዚቃ፣ ትምህርት"
                    value={nameAm}
                    onChange={(e) => setNameAm(e.target.value)}
                    className="rounded-xl"
                  />
                </div>
              </div>

              {/* Multilingual Descriptions */}
              <div className="p-3.5 rounded-xl bg-muted/40 border border-border/60 space-y-3">
                <div className="flex items-center gap-2 text-xs font-bold text-foreground">
                  <LanguagesIcon className="h-4 w-4 text-primary" />
                  Descriptions (Separated by Language)
                </div>

                <div className="space-y-1.5">
                  <div className="flex items-center justify-between">
                    <Label htmlFor="cat-desc-en" className="text-xs font-semibold">
                      English Description
                    </Label>
                    <Badge variant="outline" className="text-[10px] font-bold text-blue-600 bg-blue-500/10">
                      EN
                    </Badge>
                  </div>
                  <Input
                    id="cat-desc-en"
                    placeholder="Brief description of stories and topics"
                    value={descEn}
                    onChange={(e) => setDescEn(e.target.value)}
                    className="rounded-xl"
                  />
                </div>

                <div className="space-y-1.5">
                  <div className="flex items-center justify-between">
                    <Label htmlFor="cat-desc-am" className="text-xs font-semibold">
                      Amharic Description (የአማርኛ መግለጫ)
                    </Label>
                    <Badge variant="outline" className="text-[10px] font-bold text-amber-700 dark:text-amber-400 bg-amber-500/10">
                      አማርኛ
                    </Badge>
                  </div>
                  <Input
                    id="cat-desc-am"
                    placeholder="የቪዲዮው ይዘት አጭር ማብራሪያ"
                    value={descAm}
                    onChange={(e) => setDescAm(e.target.value)}
                    className="rounded-xl"
                  />
                </div>
              </div>

              {/* Slug */}
              <div className="space-y-1.5">
                <Label htmlFor="cat-slug" className="text-xs font-semibold">Unique Slug</Label>
                <Input
                  id="cat-slug"
                  placeholder="e.g. tales, animation, education"
                  value={slug}
                  onChange={(e) => setSlug(e.target.value)}
                  className="rounded-xl font-mono text-xs"
                />
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="cat-age" className="text-xs font-semibold">Target Age Bracket</Label>
                  <select
                    id="cat-age"
                    value={ageEligibility}
                    onChange={(e) =>
                      setAgeEligibility(
                        e.target.value as "TODDLER" | "PRESCHOOL" | "SCHOOL_AGE" | "PRE_TEEN"
                      )
                    }
                    className="w-full h-9 px-3 rounded-xl border border-input bg-background text-sm font-medium focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-ring"
                  >
                    <option value="TODDLER">Toddler (Age 0-3)</option>
                    <option value="PRESCHOOL">Preschool (Age 4-6)</option>
                    <option value="SCHOOL_AGE">School Age (Age 7-9)</option>
                    <option value="PRE_TEEN">Pre-Teen (Age 10-12)</option>
                  </select>
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="cat-order" className="text-xs font-semibold">Display Priority</Label>
                  <Input
                    id="cat-order"
                    type="number"
                    min="1"
                    value={displayOrder}
                    onChange={(e) => setDisplayOrder(e.target.value)}
                    className="rounded-xl"
                  />
                </div>
              </div>

              {/* Active Status */}
              <div className="flex items-center justify-between p-3 rounded-xl bg-secondary/50 border border-border/40">
                <div className="space-y-0.5">
                  <Label htmlFor="cat-active" className="text-sm font-bold">Category Status</Label>
                  <p className="text-xs text-muted-foreground">
                    Active categories appear in mobile search and discovery tabs.
                  </p>
                </div>
                <select
                  id="cat-active"
                  value={isActive ? "true" : "false"}
                  onChange={(e) => setIsActive(e.target.value === "true")}
                  className="h-8 px-3 rounded-lg border border-input bg-background text-xs font-bold"
                >
                  <option value="true">Active</option>
                  <option value="false">Inactive</option>
                </select>
              </div>
            </div>

            <DialogFooter>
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
                ) : editingCategory ? (
                  <PencilIcon className="h-4 w-4 mr-1.5" />
                ) : (
                  <PlusIcon className="h-4 w-4 mr-1.5" />
                )}
                {editingCategory ? "Update Category" : "Save Category"}
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </div>
  );
}
