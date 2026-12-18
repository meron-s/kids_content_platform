"use client";

import { useEffect, useState, useCallback } from "react";
import { usePathname, useRouter } from "next/navigation";
import { Separator } from "@/components/ui/separator";
import { SidebarTrigger } from "@/components/ui/sidebar";
import { Bell, CheckCheck } from "lucide-react";
import { adminService, AdminNotificationItem } from "@/services/admin.service";

export function SiteHeader() {
  const pathname = usePathname();
  const router = useRouter();
  const [notifications, setNotifications] = useState<AdminNotificationItem[]>([]);
  const [unreadCount, setUnreadCount] = useState(0);
  const [openNotif, setOpenNotif] = useState(false);

  const loadNotifications = useCallback(async () => {
    try {
      const res = await adminService.getNotifications(25);
      if (res) {
        setNotifications(res.items || []);
        setUnreadCount(res.unreadCount || 0);
      }
    } catch {
      // ignore on unauthenticated screens
    }
  }, []);

  useEffect(() => {
    loadNotifications();
    const timer = setInterval(loadNotifications, 45000);
    return () => clearInterval(timer);
  }, [loadNotifications]);

  const handleMarkRead = async (item: AdminNotificationItem) => {
    if (!item.isRead) {
      setNotifications((prev) =>
        prev.map((n) => (n.id === item.id ? { ...n, isRead: true } : n)),
      );
      setUnreadCount((c) => Math.max(0, c - 1));
      await adminService.markNotificationRead(item.id).catch(() => {});
    }
    setOpenNotif(false);
    if (item.entityType === "CreatorProfile" && item.entityId) {
      router.push(`/dashboard/creators/${item.entityId}`);
    } else if (item.entityType === "CreatorWithdrawal") {
      router.push("/dashboard/payouts");
    }
  };

  const handleMarkAllRead = async () => {
    setNotifications((prev) => prev.map((n) => ({ ...n, isRead: true })));
    setUnreadCount(0);
    await adminService.markAllNotificationsRead().catch(() => {});
  };

  const getPageTitle = () => {
    if (pathname.includes("/payouts")) return "Monetization & Creator Payouts";
    if (pathname.includes("/videos")) return "Video Approvals & Moderation";
    if (pathname.includes("/creators")) return "Creator Studio Approvals";
    if (pathname.includes("/users")) return "User & Family Directory";
    return "Operations & Analytics Overview";
  };

  return (
    <header className="relative flex h-(--header-height) shrink-0 items-center justify-between border-b border-border/70 bg-card/70 backdrop-blur-md px-4 lg:px-6 transition-[width,height] ease-linear group-has-data-[collapsible=icon]/sidebar-wrapper:h-(--header-height) font-sans text-foreground z-30">
      <div className="flex items-center gap-2">
        <SidebarTrigger className="-ml-1 text-muted-foreground hover:text-foreground cursor-pointer" />
        <Separator orientation="vertical" className="mx-1 h-4 bg-border" />
        <div className="flex items-center gap-2">
          <span className="text-xs font-semibold text-muted-foreground">Ethio Kids</span>
          <span className="text-muted-foreground/40">/</span>
          <span className="text-xs font-bold text-foreground">{getPageTitle()}</span>
        </div>
      </div>

      <div className="flex items-center gap-2.5">
        {/* Notifications Bell Dropdown */}
        <div className="relative">
          <button
            type="button"
            onClick={() => {
              const next = !openNotif;
              setOpenNotif(next);
              if (next) loadNotifications();
            }}
            className="relative h-8 w-8 rounded-full border border-border/70 bg-secondary/50 hover:bg-secondary flex items-center justify-center cursor-pointer transition"
            title="Admin Notifications"
          >
            <Bell className="h-4 w-4 text-foreground" />
            {unreadCount > 0 && (
              <span className="absolute -top-1 -right-1 min-w-[17px] h-[17px] px-1 rounded-full bg-destructive text-[10px] font-black text-white flex items-center justify-center">
                {unreadCount > 9 ? "9+" : unreadCount}
              </span>
            )}
          </button>

          {openNotif && (
            <div className="absolute right-0 mt-2 w-80 sm:w-96 rounded-2xl border border-border bg-card shadow-xl z-50 overflow-hidden">
              <div className="flex items-center justify-between px-4 py-3 border-b border-border/60 bg-muted/30">
                <span className="text-xs font-black text-foreground">
                  Notifications ({unreadCount} unread)
                </span>
                {unreadCount > 0 && (
                  <button
                    type="button"
                    onClick={handleMarkAllRead}
                    className="inline-flex items-center gap-1 text-[11px] font-bold text-primary hover:underline cursor-pointer"
                  >
                    <CheckCheck className="h-3.5 w-3.5" />
                    Mark all read
                  </button>
                )}
              </div>

              <div className="max-h-80 overflow-y-auto divide-y divide-border/50">
                {notifications.length === 0 ? (
                  <div className="p-6 text-center text-xs text-muted-foreground">
                    No notifications yet.
                  </div>
                ) : (
                  notifications.map((n) => (
                    <button
                      key={n.id}
                      type="button"
                      onClick={() => handleMarkRead(n)}
                      className={`w-full text-left px-4 py-3 hover:bg-muted/40 transition flex items-start gap-2.5 cursor-pointer ${
                        !n.isRead ? "bg-primary/5" : ""
                      }`}
                    >
                      <span
                        className={`mt-1.5 h-2 w-2 rounded-full shrink-0 ${
                          !n.isRead ? "bg-primary" : "bg-transparent"
                        }`}
                      />
                      <div className="min-w-0 flex-1 space-y-0.5">
                        <p className="text-xs font-extrabold text-foreground truncate">
                          {n.title}
                        </p>
                        <p className="text-[11px] text-muted-foreground leading-snug">
                          {n.message}
                        </p>
                        <p className="text-[10px] text-muted-foreground/70">
                          {new Date(n.createdAt).toLocaleString()}
                        </p>
                      </div>
                    </button>
                  ))
                )}
              </div>
            </div>
          )}
        </div>
      </div>
    </header>
  );
}
