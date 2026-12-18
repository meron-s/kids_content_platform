"use client";

import * as React from "react";
import { Loader2, Search, X } from "lucide-react";
import { Input } from "@/components/ui/input";
import { cn } from "@/lib/utils";

type SearchInputProps = Omit<
  React.ComponentProps<"input">,
  "value" | "onChange" | "type"
> & {
  value: string;
  onValueChange: (value: string) => void;
  containerClassName?: string;
  isLoading?: boolean;
};

export function SearchInput({
  value,
  onValueChange,
  containerClassName,
  className,
  placeholder = "Search...",
  onKeyDown,
  isLoading = false,
  ...props
}: SearchInputProps) {
  const handleKeyDown = (event: React.KeyboardEvent<HTMLInputElement>) => {
    // Search is local/API-driven. Prevent an accidental form submission
    // (and the resulting navigation/404) when the user presses Enter.
    if (event.key === "Enter") {
      event.preventDefault();
      return;
    }
    onKeyDown?.(event);
  };

  return (
    <div className={cn("relative w-full sm:w-80", containerClassName)}>
      <Search className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
      <Input
        {...props}
        type="search"
        value={value}
        onChange={(event) => onValueChange(event.target.value)}
        onKeyDown={handleKeyDown}
        placeholder={placeholder}
        autoComplete="off"
        className={cn(
          "h-10 rounded-2xl pl-9.5 pr-9 text-sm font-medium [&::-webkit-search-cancel-button]:hidden",
          className,
        )}
      />
      {isLoading ? (
        <Loader2 className="absolute right-3 top-1/2 h-3.5 w-3.5 -translate-y-1/2 animate-spin text-muted-foreground" />
      ) : value.length > 0 ? (
        <button
          type="button"
          onClick={() => onValueChange("")}
          aria-label="Clear search"
          title="Clear search"
          className="absolute right-2 top-1/2 flex h-6 w-6 -translate-y-1/2 cursor-pointer items-center justify-center rounded-full text-muted-foreground transition hover:bg-muted hover:text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
        >
          <X className="h-3.5 w-3.5" />
        </button>
      ) : null}
    </div>
  );
}
