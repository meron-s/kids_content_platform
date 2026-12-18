"use client";

import React, { useEffect, useState, useCallback, useRef } from "react";
import { adminService, AdminUserListItem } from "@/services/admin.service";
import { UserManagementTable } from "@/components/user-management-table";
import { Button } from "@/components/ui/button";
import { RefreshCw, Users } from "lucide-react";
import { toast } from "sonner";

export default function UserDirectoryPage() {
  const [users, setUsers] = useState<AdminUserListItem[]>([]);
  const [isLoading, setIsLoading] = useState<boolean>(true);
  const [isRefreshing, setIsRefreshing] = useState<boolean>(false);
  const [isSearching, setIsSearching] = useState<boolean>(false);
  const [searchQuery, setSearchQuery] = useState("");
  const [roleFilter, setRoleFilter] = useState("ALL");
  const [statusFilter, setStatusFilter] = useState("ALL");
  const requestIdRef = useRef(0);

  const fetchUsers = useCallback(
    async (showSearchSpinner = false) => {
      const requestId = ++requestIdRef.current;
      if (showSearchSpinner) setIsSearching(true);

      try {
        const res = await adminService.getUsers({
          limit: 100,
          search: searchQuery.trim() || undefined,
          role: roleFilter === "ALL" ? undefined : roleFilter,
          status: statusFilter === "ALL" ? undefined : statusFilter,
        });

        // Ignore responses from older requests so fast typing cannot
        // overwrite newer search results.
        if (requestId === requestIdRef.current) {
          setUsers(res.users);
        }
      } catch (err) {
        if (requestId === requestIdRef.current) {
          toast.error(
            err instanceof Error ? err.message : "Failed to load users",
          );
        }
      } finally {
        if (requestId === requestIdRef.current) {
          setIsLoading(false);
          setIsRefreshing(false);
          setIsSearching(false);
        }
      }
    },
    [searchQuery, roleFilter, statusFilter],
  );

  useEffect(() => {
    const timer = setTimeout(() => fetchUsers(true), 250);
    return () => clearTimeout(timer);
  }, [fetchUsers]);

  const handleRefresh = () => {
    setIsRefreshing(true);
    fetchUsers();
  };

  return (
    <div className="space-y-6">
      {/* Page Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 bg-card/60 backdrop-blur-md p-6 rounded-3xl border border-border/80 shadow-xs">
        <div className="space-y-1">
          <div className="flex items-center gap-2.5">
            <div className="h-9 w-9 rounded-2xl bg-emerald-500/15 flex items-center justify-center text-emerald-500">
              <Users className="h-5 w-5" />
            </div>
            <h1 className="text-2xl font-black tracking-tight text-foreground">
              User & Family Directory
            </h1>
          </div>
          <p className="text-xs text-muted-foreground max-w-2xl leading-relaxed">
            Manage registered parent accounts, creator credentials, and administrative roles. Suspend or reactivate platform access.
          </p>
        </div>

        <Button
          size="sm"
          variant="outline"
          disabled={isRefreshing}
          onClick={handleRefresh}
          className="border-border bg-card text-foreground hover:bg-secondary rounded-2xl h-10 px-4 text-xs font-bold self-start sm:self-auto shadow-xs cursor-pointer"
        >
          <RefreshCw className={`h-3.5 w-3.5 mr-2 text-primary ${isRefreshing ? "animate-spin" : ""}`} />
          {isRefreshing ? "Refreshing..." : "Refresh Users"}
        </Button>
      </div>

      {/* User Management Table */}
      <UserManagementTable
        initialUsers={users}
        onRefresh={fetchUsers}
        searchQuery={searchQuery}
        onSearchChange={setSearchQuery}
        roleFilter={roleFilter}
        onRoleFilterChange={setRoleFilter}
        statusFilter={statusFilter}
        onStatusFilterChange={setStatusFilter}
        isSearching={isSearching || isLoading}
      />
    </div>
  );
}
