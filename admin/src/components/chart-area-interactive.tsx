"use client"

import * as React from "react"
import { Area, AreaChart, CartesianGrid, XAxis } from "recharts"

import { useIsMobile } from "@/hooks/use-mobile"
import type { DashboardActivityPoint } from "@/services/admin.service"
import {
  Card,
  CardAction,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card"
import {
  ChartContainer,
  ChartTooltip,
  ChartTooltipContent,
  type ChartConfig,
} from "@/components/ui/chart"
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select"
import {
  ToggleGroup,
  ToggleGroupItem,
} from "@/components/ui/toggle-group"

export const description = "Interactive platform activity area chart"

const chartConfig = {
  activity: {
    label: "Activity",
  },
  watchMinutes: {
    label: "Watch Minutes",
    color: "var(--primary)",
  },
  newUsers: {
    label: "New Signups",
    color: "#0ea5e9",
  },
} satisfies ChartConfig

function formatChartDate(value: string): string {
  const date = new Date(`${value}T00:00:00`)
  if (Number.isNaN(date.getTime())) return value
  return date.toLocaleDateString("en-US", {
    month: "short",
    day: "numeric",
  })
}

export function ChartAreaInteractive({
  data = [],
  isLoading = false,
}: {
  data?: DashboardActivityPoint[]
  isLoading?: boolean
}) {
  const isMobile = useIsMobile()
  const [timeRange, setTimeRange] = React.useState("90d")

  React.useEffect(() => {
    if (isMobile) {
      setTimeRange("7d")
    }
  }, [isMobile])

  const filteredData = React.useMemo(() => {
    if (!data.length) return []
    const daysToKeep = timeRange === "7d" ? 7 : timeRange === "30d" ? 30 : 90
    return data.slice(-daysToKeep)
  }, [data, timeRange])

  const totals = React.useMemo(() => {
    return filteredData.reduce(
      (acc, point) => ({
        watchMinutes: acc.watchMinutes + (point.watchMinutes || 0),
        newUsers: acc.newUsers + (point.newUsers || 0),
      }),
      { watchMinutes: 0, newUsers: 0 },
    )
  }, [filteredData])

  const rangeLabel =
    timeRange === "7d"
      ? "Last 7 days"
      : timeRange === "30d"
        ? "Last 30 days"
        : "Last 3 months"

  return (
    <Card className="@container/card border-0 shadow-none bg-transparent">
      <CardHeader>
        <CardTitle>Platform Activity &amp; Growth</CardTitle>
        <CardDescription>
          <span className="hidden @[540px]/card:block">
            {totals.watchMinutes.toLocaleString()} watch mins ·{" "}
            {totals.newUsers.toLocaleString()} new signups ({rangeLabel})
          </span>
          <span className="@[540px]/card:hidden">{rangeLabel}</span>
        </CardDescription>
        <CardAction>
          <ToggleGroup
            multiple={false}
            value={timeRange ? [timeRange] : []}
            onValueChange={(value) => {
              setTimeRange(value[0] ?? "90d")
            }}
            variant="outline"
            className="hidden *:data-[slot=toggle-group-item]:px-4! @[767px]/card:flex"
          >
            <ToggleGroupItem value="90d">Last 3 months</ToggleGroupItem>
            <ToggleGroupItem value="30d">Last 30 days</ToggleGroupItem>
            <ToggleGroupItem value="7d">Last 7 days</ToggleGroupItem>
          </ToggleGroup>
          <Select
            value={timeRange}
            onValueChange={(value) => {
              if (value !== null) {
                setTimeRange(value)
              }
            }}
          >
            <SelectTrigger
              className="flex w-40 **:data-[slot=select-value]:block **:data-[slot=select-value]:truncate @[767px]/card:hidden"
              size="sm"
              aria-label="Select time range"
            >
              <SelectValue placeholder="Last 3 months" />
            </SelectTrigger>
            <SelectContent className="rounded-xl">
              <SelectItem value="90d" className="rounded-lg">
                Last 3 months
              </SelectItem>
              <SelectItem value="30d" className="rounded-lg">
                Last 30 days
              </SelectItem>
              <SelectItem value="7d" className="rounded-lg">
                Last 7 days
              </SelectItem>
            </SelectContent>
          </Select>
        </CardAction>
      </CardHeader>
      <CardContent className="px-2 pt-4 sm:px-6 sm:pt-6">
        {isLoading ? (
          <div className="flex h-[250px] w-full items-center justify-center text-xs text-muted-foreground">
            Loading platform activity...
          </div>
        ) : filteredData.length === 0 ? (
          <div className="flex h-[250px] w-full items-center justify-center text-xs text-muted-foreground">
            No activity recorded yet.
          </div>
        ) : (
          <ChartContainer
            config={chartConfig}
            className="aspect-auto h-[250px] w-full"
          >
            <AreaChart data={filteredData}>
              <defs>
                <linearGradient id="fillWatchMinutes" x1="0" y1="0" x2="0" y2="1">
                  <stop
                    offset="5%"
                    stopColor="var(--color-watchMinutes)"
                    stopOpacity={0.75}
                  />
                  <stop
                    offset="95%"
                    stopColor="var(--color-watchMinutes)"
                    stopOpacity={0.05}
                  />
                </linearGradient>
                <linearGradient id="fillNewUsers" x1="0" y1="0" x2="0" y2="1">
                  <stop
                    offset="5%"
                    stopColor="var(--color-newUsers)"
                    stopOpacity={0.7}
                  />
                  <stop
                    offset="95%"
                    stopColor="var(--color-newUsers)"
                    stopOpacity={0.05}
                  />
                </linearGradient>
              </defs>
              <CartesianGrid vertical={false} />
              <XAxis
                dataKey="date"
                tickLine={false}
                axisLine={false}
                tickMargin={8}
                minTickGap={32}
                tickFormatter={(value) => formatChartDate(String(value))}
              />
              <ChartTooltip
                cursor={false}
                content={
                  <ChartTooltipContent
                    labelFormatter={(value) => {
                      if (!value) return ""
                      return formatChartDate(String(value))
                    }}
                    indicator="dot"
                  />
                }
              />
              <Area
                dataKey="watchMinutes"
                type="monotone"
                fill="url(#fillWatchMinutes)"
                stroke="var(--color-watchMinutes)"
                strokeWidth={2}
              />
              <Area
                dataKey="newUsers"
                type="monotone"
                fill="url(#fillNewUsers)"
                stroke="var(--color-newUsers)"
                strokeWidth={2}
              />
            </AreaChart>
          </ChartContainer>
        )}
      </CardContent>
    </Card>
  )
}
