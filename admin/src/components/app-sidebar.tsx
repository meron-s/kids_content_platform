"use client"

import * as React from "react"
import Link from "next/link"
import { usePathname } from "next/navigation"
import { NavUser } from "@/components/nav-user"
import {
  Sidebar,
  SidebarContent,
  SidebarFooter,
  SidebarHeader,
  SidebarMenu,
  SidebarMenuButton,
  SidebarMenuItem,
  SidebarGroup,
  SidebarGroupLabel,
  SidebarGroupContent,
} from "@/components/ui/sidebar"
import {
  LayoutDashboardIcon,
  VideoIcon,
  UsersIcon,
  CheckCircle2Icon,
  FilmIcon,
  FolderTreeIcon,
  SparklesIcon,
  CreditCardIcon,
  ShieldAlertIcon,
  WalletIcon,
} from "lucide-react"
import { adminService } from "@/services/admin.service"

export function AppSidebar({ ...props }: React.ComponentProps<typeof Sidebar>) {
  const pathname = usePathname()
  const [pendingCount, setPendingCount] = React.useState<number | null>(null)

  React.useEffect(() => {
    adminService
      .getDashboard()
      .then((data) => {
        if (data?.metrics?.pendingVideos !== undefined) {
          setPendingCount(data.metrics.pendingVideos)
        }
      })
      .catch(() => {
        // silent fail on sidebar counter
      })
  }, [pathname])

  const navItems = [
    {
      title: "Dashboard Overview",
      url: "/dashboard",
      icon: LayoutDashboardIcon,
      badge: "Stats",
      active: pathname === "/dashboard",
    },
    {
      title: "Video Approvals",
      url: "/dashboard/videos",
      icon: VideoIcon,
      badge: pendingCount && pendingCount > 0 ? `${pendingCount} Pending` : "Queue",
      isPendingBadge: pendingCount !== null && pendingCount > 0,
      active: pathname.startsWith("/dashboard/videos"),
    },
    {
      title: "Video Categories",
      url: "/dashboard/categories",
      icon: FolderTreeIcon,
      active: pathname.startsWith("/dashboard/categories"),
    },
    {
      title: "Avatars & Heroes",
      url: "/dashboard/avatars",
      icon: SparklesIcon,
      badge: "Config",
      active: pathname.startsWith("/dashboard/avatars"),
    },
    {
      title: "Creator Studios",
      url: "/dashboard/creators",
      icon: CheckCircle2Icon,
      active: pathname.startsWith("/dashboard/creators"),
    },
    {
      title: "Creator Payouts",
      url: "/dashboard/payouts",
      icon: WalletIcon,
      badge: "Pay",
      active: pathname.startsWith("/dashboard/payouts"),
    },
    {
      title: "User Directory",
      url: "/dashboard/users",
      icon: UsersIcon,
      active: pathname.startsWith("/dashboard/users"),
    },
    {
      title: "Subscription Plans",
      url: "/dashboard/subscriptions",
      icon: CreditCardIcon,
      badge: "Pricing",
      active: pathname.startsWith("/dashboard/subscriptions"),
    },
    {
      title: "Disputes & Reports",
      url: "/dashboard/disputes",
      icon: ShieldAlertIcon,
      badge: "Safety",
      active: pathname.startsWith("/dashboard/disputes"),
    },
  ]

  return (
    <Sidebar collapsible="icon" {...props} className="border-r border-sidebar-border bg-sidebar font-sans text-sidebar-foreground">
      <SidebarHeader className="border-b border-sidebar-border p-3.5">
        <SidebarMenu>
          <SidebarMenuItem>
            <SidebarMenuButton size="lg" className="hover:bg-sidebar-accent/50 data-[state=open]:bg-sidebar-accent rounded-2xl h-13 px-2.5">
              <div className="flex aspect-square size-10 shrink-0 items-center justify-center rounded-2xl bg-primary text-primary-foreground shadow-md glow-primary-sm">
                <FilmIcon className="size-5.5 stroke-[2.3]" />
              </div>
              <div className="grid flex-1 text-left text-sm leading-tight ml-2 group-data-[collapsible=icon]:hidden">
                <span className="font-black text-foreground text-base tracking-tight flex items-center gap-1.5 whitespace-nowrap">
                  Ethio Kids
                  <span className="text-[10px] bg-primary/20 text-[#2D5A07] dark:text-primary px-2 py-0.5 rounded font-black uppercase">
                    Admin
                  </span>
                </span>
                <span className="text-xs text-muted-foreground font-semibold whitespace-nowrap">Operations & Safety</span>
              </div>
            </SidebarMenuButton>
          </SidebarMenuItem>
        </SidebarMenu>
      </SidebarHeader>

      <SidebarContent className="px-2.5 py-4">
        <SidebarGroup className="p-1">
          <SidebarGroupLabel className="text-muted-foreground text-[11px] font-black uppercase tracking-wider px-2.5 mb-2.5">
            Operations & Control
          </SidebarGroupLabel>
          <SidebarGroupContent>
            <SidebarMenu className="space-y-1">
              {navItems.map((item) => {
                return (
                  <SidebarMenuItem key={item.title}>
                    <SidebarMenuButton
                      render={<Link href={item.url} />}
                      isActive={item.active}
                      tooltip={item.title}
                      className="rounded-xl px-3 py-2.5 text-muted-foreground hover:text-foreground hover:bg-sidebar-accent data-[active=true]:bg-primary data-[active=true]:text-primary-foreground data-[active=true]:font-bold transition-all shadow-xs cursor-pointer h-10.5 gap-2.5"
                    >
                      <item.icon className="size-[18px] shrink-0" />
                      <span className="flex-1 whitespace-nowrap text-[13.5px] font-semibold tracking-tight group-data-[collapsible=icon]:hidden">
                        {item.title}
                      </span>
                      {item.badge && (
                        <span className={`ml-auto shrink-0 whitespace-nowrap text-[10.5px] font-bold px-2 py-0.5 rounded-full group-data-[collapsible=icon]:hidden ${
                          item.isPendingBadge
                            ? "bg-amber-500/20 text-amber-600 dark:text-amber-400 border border-amber-500/30"
                            : item.active
                            ? "bg-[#04253A] text-primary"
                            : "bg-secondary text-secondary-foreground"
                        }`}>
                          {item.badge}
                        </span>
                      )}
                    </SidebarMenuButton>
                  </SidebarMenuItem>
                )
              })}
            </SidebarMenu>
          </SidebarGroupContent>
        </SidebarGroup>
      </SidebarContent>

      <SidebarFooter className="border-t border-sidebar-border p-3">
        <NavUser />
      </SidebarFooter>
    </Sidebar>
  )
}
