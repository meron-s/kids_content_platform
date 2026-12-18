"use client";

import React, { useState } from "react";
import Link from "next/link";
import { AdminUserListItem, adminService } from "@/services/admin.service";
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
  Users,
  Loader2,
  ShieldCheck,
  UserX,
  UserCheck,
  Mail,
  Phone,
  Pencil,
  Eye,
} from "lucide-react";
import { toast } from "sonner";

interface Props {
  initialUsers: AdminUserListItem[];
  onRefresh: () => void;
  searchQuery: string;
  onSearchChange: (value: string) => void;
  roleFilter: string;
  onRoleFilterChange: (value: string) => void;
  statusFilter: string;
  onStatusFilterChange: (value: string) => void;
  isSearching?: boolean;
}

export function UserManagementTable({
  initialUsers,
  onRefresh,
  searchQuery,
  onSearchChange,
  roleFilter,
  onRoleFilterChange,
  statusFilter,
  onStatusFilterChange,
  isSearching = false,
}: Props) {
  const [users, setUsers] = useState<AdminUserListItem[]>(initialUsers);
  const [processingId, setProcessingId] = useState<string | null>(null);

  // Edit User State
  const [editingUser, setEditingUser] = useState<AdminUserListItem | null>(null);
  const [editFullName, setEditFullName] = useState("");
  const [editPhone, setEditPhone] = useState("");
  const [editRole, setEditRole] = useState("PARENT");
  const [editStatus, setEditStatus] = useState("ACTIVE");
  const [isSavingEdit, setIsSavingEdit] = useState(false);

  React.useEffect(() => {
    setUsers(initialUsers);
  }, [initialUsers]);

  const handleOpenEdit = (u: AdminUserListItem) => {
    setEditingUser(u);
    const profileName =
      u.parentProfile?.fullName || u.creatorProfile?.displayName || "";
    setEditFullName(profileName);
    setEditPhone(u.phone || "");
    setEditRole(u.role);
    setEditStatus(u.status);
  };

  const handleSaveEdit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!editingUser) return;

    setIsSavingEdit(true);
    try {
      await adminService.updateUser(editingUser.id, {
        role: editRole,
        status: editStatus,
        phone: editPhone.trim() || undefined,
        fullName: editFullName.trim() || undefined,
      });
      toast.success(`User ${editingUser.email} updated successfully`);
      setEditingUser(null);
      onRefresh();
    } catch {
      toast.error("Failed to update user");
    } finally {
      setIsSavingEdit(false);
    }
  };

  const handleToggleStatus = async (user: AdminUserListItem) => {
    const nextStatus = user.status === "ACTIVE" ? "SUSPENDED" : "ACTIVE";
    setProcessingId(user.id);
    try {
      const updated = await adminService.updateUserStatus(user.id, nextStatus as any);
      setUsers((prev) =>
        prev.map((u) => (u.id === user.id ? { ...u, status: updated.status } : u)),
      );
      toast.success(`User ${user.email} marked as ${nextStatus}`);
      onRefresh();
    } catch {
      toast.error("Failed to update user status");
    } finally {
      setProcessingId(null);
    }
  };

  const getRoleBadge = (role: string) => {
    switch (role) {
      case "SUPER_ADMIN":
        return <Badge className="bg-purple-500/15 text-purple-600 dark:text-purple-400 border-purple-500/30 text-xs font-bold rounded-lg">Super Admin</Badge>;
      case "ADMIN":
        return <Badge className="bg-blue-500/15 text-blue-600 dark:text-blue-400 border-blue-500/30 text-xs font-bold rounded-lg">Admin</Badge>;
      case "CREATOR":
        return <Badge className="bg-primary/20 text-[#2D5A07] dark:text-primary border-primary/40 text-xs font-bold rounded-lg">Creator Studio</Badge>;
      default:
        return <Badge variant="outline" className="bg-secondary/70 border-border/70 text-xs font-medium rounded-lg">Parent</Badge>;
    }
  };

  const normalizedQuery = searchQuery.trim().toLowerCase();
  const hasActiveFilters =
    normalizedQuery.length > 0 ||
    roleFilter !== "ALL" ||
    statusFilter !== "ALL";

  const filteredUsers = users.filter((u) => {
    if (roleFilter !== "ALL" && u.role !== roleFilter) return false;
    if (statusFilter !== "ALL" && u.status !== statusFilter) return false;
    if (!normalizedQuery) return true;

    const email = u.email?.toLowerCase() ?? "";
    const phone = u.phone?.toLowerCase() ?? "";
    const profileName = (
      u.parentProfile?.fullName ??
      u.creatorProfile?.displayName ??
      ""
    ).toLowerCase();

    return (
      email.includes(normalizedQuery) ||
      phone.includes(normalizedQuery) ||
      profileName.includes(normalizedQuery)
    );
  });

  return (
    <div className="space-y-4">
      {/* Search and Filters Bar */}
      <div className="flex flex-col sm:flex-row gap-3 items-center justify-between">
        <div className="relative w-full sm:w-80">
          <SearchInput
            placeholder="Search users by email, phone, name..."
            value={searchQuery}
            onValueChange={onSearchChange}
            isLoading={isSearching}
          />
        </div>

        <div className="flex items-center gap-2 overflow-x-auto w-full sm:w-auto p-1 bg-muted/40 rounded-2xl border border-border/50">
          {[
            { id: "ALL", label: "All Roles" },
            { id: "PARENT", label: "Parents" },
            { id: "CREATOR", label: "Creators" },
            { id: "ADMIN", label: "Admins" },
          ].map((tab) => (
            <button
              key={tab.id}
              type="button"
              onClick={() => onRoleFilterChange(tab.id)}
              className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all ${
                roleFilter === tab.id
                  ? "bg-primary text-primary-foreground shadow-xs"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              {tab.label}
            </button>
          ))}

          <div className="h-4 w-px bg-border/80 mx-1" />

          {[
            { id: "ALL", label: "All Status" },
            { id: "ACTIVE", label: "Active" },
            { id: "SUSPENDED", label: "Suspended" },
          ].map((tab) => (
            <button
              key={tab.id}
              type="button"
              onClick={() => onStatusFilterChange(tab.id)}
              className={`px-2.5 py-1.5 rounded-xl text-xs font-bold transition-all ${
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

      {/* Main Table Card */}
      <div className="rounded-3xl border border-border/70 bg-card overflow-hidden shadow-xs">
        {filteredUsers.length === 0 ? (
          <div className="flex flex-col items-center justify-center p-16 text-center space-y-3">
            <div className="h-14 w-14 rounded-2xl bg-secondary flex items-center justify-center text-muted-foreground">
              <Users className="h-7 w-7" />
            </div>
            <h3 className="text-base font-bold text-foreground">
              {hasActiveFilters ? "No matching users found" : "No users found"}
            </h3>
            <p className="text-xs text-muted-foreground max-w-sm">
              {hasActiveFilters
                ? "Try adjusting your search query or role/status filters."
                : "Registered parents and creators will appear here."}
            </p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left border-collapse text-sm">
              <thead>
                <tr className="border-b border-border/60 bg-muted/30 text-xs font-bold text-muted-foreground uppercase tracking-wider">
                  <th className="py-4 px-5">User Contact</th>
                  <th className="py-4 px-5">Role</th>
                  <th className="py-4 px-5">Profile Name</th>
                  <th className="py-4 px-5">Subscription</th>
                  <th className="py-4 px-5">Status</th>
                  <th className="py-4 px-5">Registered</th>
                  <th className="py-4 px-5 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border/50">
                {filteredUsers.map((u) => {
                  const isProcessing = processingId === u.id;
                  const profileName =
                    u.parentProfile?.fullName || u.creatorProfile?.displayName || "System Account";

                  return (
                    <tr key={u.id} className="hover:bg-muted/30 transition">
                      <td className="py-4 px-5">
                        <div className="text-xs space-y-0.5">
                          <p className="font-extrabold text-foreground flex items-center gap-1.5">
                            <Mail className="h-3.5 w-3.5 text-muted-foreground" />
                            {u.email}
                          </p>
                          {u.phone && (
                            <p className="text-muted-foreground flex items-center gap-1.5">
                              <Phone className="h-3.5 w-3.5 text-muted-foreground" />
                              {u.phone}
                            </p>
                          )}
                        </div>
                      </td>

                      <td className="py-4 px-5">
                        {getRoleBadge(u.role)}
                      </td>

                      <td className="py-4 px-5 text-xs font-bold text-foreground/90">
                        {profileName}
                      </td>

                      <td className="py-4 px-5">
                        {u.subscription?.isActive ? (
                          <Badge className="bg-primary/20 text-[#2D5A07] dark:text-primary border-primary/40 text-xs font-bold rounded-lg px-2.5 py-0.5 flex items-center gap-1 w-fit">
                            ★ Active: {u.subscription.interval === "ANNUAL" ? "Yearly" : u.subscription.interval === "QUARTERLY" ? "Quarterly" : "Monthly"}
                            {typeof u.subscription.daysRemaining === "number" && (
                              <span className="text-[10px] font-semibold opacity-80">({u.subscription.daysRemaining}d)</span>
                            )}
                          </Badge>
                        ) : u.role === "PARENT" ? (
                          <Badge variant="outline" className="bg-secondary/60 text-muted-foreground border-border/60 text-xs font-medium rounded-lg px-2 py-0.5">
                            Free / Inactive
                          </Badge>
                        ) : (
                          <span className="text-xs text-muted-foreground">—</span>
                        )}
                      </td>

                      <td className="py-4 px-5">
                        {u.status === "ACTIVE" ? (
                          <Badge className="bg-emerald-500/15 text-emerald-600 dark:text-emerald-400 border-emerald-500/30 text-xs font-semibold rounded-lg px-2.5 py-0.5">
                            Active
                          </Badge>
                        ) : (
                          <Badge className="bg-destructive/15 text-destructive border-destructive/30 text-xs font-semibold rounded-lg px-2.5 py-0.5">
                            {u.status}
                          </Badge>
                        )}
                      </td>

                      <td className="py-4 px-5 text-xs text-muted-foreground">
                        {new Date(u.createdAt).toLocaleDateString("en-US", {
                          month: "short",
                          day: "numeric",
                          year: "numeric",
                        })}
                      </td>

                      <td className="py-4 px-5 text-right">
                        <div className="flex items-center justify-end gap-1.5">
                          <Link
                            href={`/dashboard/users/${u.id}`}
                            className="h-8 w-8 inline-flex items-center justify-center text-muted-foreground hover:text-primary hover:bg-primary/10 rounded-xl transition"
                            title="View User Details"
                          >
                            <Eye className="h-4 w-4" />
                          </Link>

                          <Button
                            size="sm"
                            variant="ghost"
                            onClick={() => handleOpenEdit(u)}
                            className="h-8 w-8 p-0 text-muted-foreground hover:text-primary hover:bg-primary/10 rounded-xl"
                            title="Edit User"
                          >
                            <Pencil className="h-4 w-4" />
                          </Button>

                          {u.role !== "SUPER_ADMIN" && (
                            <Button
                              size="sm"
                              variant="outline"
                              disabled={isProcessing}
                              onClick={() => handleToggleStatus(u)}
                              className={`text-xs font-bold rounded-xl h-8 px-3 cursor-pointer ${
                                u.status === "ACTIVE"
                                  ? "border-destructive/30 text-destructive hover:bg-destructive/10"
                                  : "border-primary/40 text-primary hover:bg-primary/10"
                              }`}
                            >
                              {isProcessing ? (
                                <Loader2 className="h-3.5 w-3.5 animate-spin" />
                              ) : u.status === "ACTIVE" ? (
                                <>
                                  <UserX className="h-3.5 w-3.5 mr-1" />
                                  Suspend
                                </>
                              ) : (
                                <>
                                  <UserCheck className="h-3.5 w-3.5 mr-1" />
                                  Reactivate
                                </>
                              )}
                            </Button>
                          )}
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

      {/* Edit User Dialog */}
      <Dialog open={!!editingUser} onOpenChange={(open) => !open && setEditingUser(null)}>
        <DialogContent className="sm:max-w-[460px] rounded-3xl">
          <form onSubmit={handleSaveEdit}>
            <DialogHeader>
              <DialogTitle className="flex items-center gap-2">
                <Pencil className="h-5 w-5 text-primary" />
                Edit User Account
              </DialogTitle>
              <DialogDescription>
                Modify user role, account standing, phone contact, and profile name.
              </DialogDescription>
            </DialogHeader>

            <div className="space-y-4 py-4">
              <div className="space-y-1.5">
                <Label htmlFor="user-email" className="text-xs font-semibold">Email Address</Label>
                <Input
                  id="user-email"
                  value={editingUser?.email || ""}
                  disabled
                  className="rounded-xl bg-muted/50 cursor-not-allowed text-xs font-mono"
                />
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="user-name" className="text-xs font-semibold">Full Profile Name</Label>
                <Input
                  id="user-name"
                  value={editFullName}
                  onChange={(e) => setEditFullName(e.target.value)}
                  className="rounded-xl"
                  placeholder="e.g. Abebe Balcha"
                />
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="user-phone" className="text-xs font-semibold">Phone Number</Label>
                <Input
                  id="user-phone"
                  value={editPhone}
                  onChange={(e) => setEditPhone(e.target.value)}
                  className="rounded-xl font-mono text-xs"
                  placeholder="+251911234567"
                />
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="user-role" className="text-xs font-semibold">Account Role</Label>
                  <select
                    id="user-role"
                    value={editRole}
                    onChange={(e) => setEditRole(e.target.value)}
                    className="w-full h-9 px-3 rounded-xl border border-input bg-background text-sm font-medium"
                  >
                    <option value="PARENT">Parent</option>
                    <option value="CREATOR">Creator Studio</option>
                    <option value="ADMIN">Admin</option>
                    <option value="SUPER_ADMIN">Super Admin</option>
                  </select>
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="user-status" className="text-xs font-semibold">Account Status</Label>
                  <select
                    id="user-status"
                    value={editStatus}
                    onChange={(e) => setEditStatus(e.target.value)}
                    className="w-full h-9 px-3 rounded-xl border border-input bg-background text-sm font-medium"
                  >
                    <option value="ACTIVE">Active</option>
                    <option value="PENDING_VERIFICATION">Pending Verification</option>
                    <option value="SUSPENDED">Suspended</option>
                    <option value="DELETED">Deactivated</option>
                  </select>
                </div>
              </div>
            </div>

            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setEditingUser(null)}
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
    </div>
  );
}
