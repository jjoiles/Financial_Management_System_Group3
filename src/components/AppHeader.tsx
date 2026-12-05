import { Link, useNavigate } from "@tanstack/react-router";
import { useAppContext } from "@/lib/app-context";
import { useAuth } from "@/lib/auth-context";
import { type UserRole } from "@/lib/mock-data";
import { ChevronDown, LogOut, Menu, ShieldCheck, User } from "lucide-react";
import RequesterNotifications from "@/components/RequesterNotifications";
import { getMfaPresentation } from "@/lib/mfa-access";
import { getAvailablePortalViews } from "@/lib/portal-views";
import { Button } from "@/components/ui/button";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";

export default function AppHeader() {
  const { role, setRole } = useAppContext();
  const { profile, user, signOut, roles: availableRoles, mfaVerified, hasTotpFactor } = useAuth();
  const navigate = useNavigate();
  const availableViews = getAvailablePortalViews(availableRoles);
  const mfa = getMfaPresentation(mfaVerified, hasTotpFactor);

  const roleOptions: { value: UserRole; label: string }[] = [
    { value: "requester", label: "Requester" },
    { value: "admin", label: "Admin / Reviewer" },
    { value: "leadership", label: "Leadership" },
  ];

  return (
    <header className="fixed left-0 right-0 top-0 z-20 flex h-16 items-center justify-between border-b border-border bg-card/90 px-4 shadow-sm shadow-primary/5 backdrop-blur lg:left-64 lg:px-6">
      <div className="flex min-w-0 items-center gap-3">
        <button
          className="flex h-9 w-9 items-center justify-center rounded-md border border-border bg-background text-muted-foreground lg:hidden"
          aria-label="Open navigation"
        >
          <Menu className="h-4 w-4" />
        </button>
        <div className="min-w-0">
          <h2 className="text-sm font-semibold font-[family-name:var(--font-display)] text-foreground sm:text-lg">
            Financial Request Management
          </h2>
          <p className="hidden text-xs text-muted-foreground md:block">
            {profile?.department ?? "University Administration"} · {mfa.detail}
          </p>
        </div>
      </div>

      <div className="flex items-center gap-2 sm:gap-3">
        <Link
          to="/login"
          aria-label={
            mfa.verified ? "Authenticator verification complete" : "Complete authenticator setup"
          }
          className={`hidden items-center gap-1.5 rounded-full border border-border px-3 py-1 text-xs font-medium md:flex ${
            mfa.verified ? "bg-success/10 text-success" : "bg-warning/10 text-warning"
          }`}
        >
          <ShieldCheck className="h-3.5 w-3.5" />
          {mfa.label}
        </Link>
        {/* Role Switcher */}
        <DropdownMenu>
          <DropdownMenuTrigger asChild>
            <Button variant="outline" size="sm" aria-label="Switch workspace view" className="shrink-0">
              <User className="h-3.5 w-3.5 text-muted-foreground" />
              <span className="capitalize">{role}</span>
              <ChevronDown className="h-3 w-3 text-muted-foreground" />
            </Button>
          </DropdownMenuTrigger>
          <DropdownMenuContent align="end" className="w-48">
            {roleOptions.filter((option) => availableViews.includes(option.value)).map((option) => (
              <DropdownMenuItem
                key={option.value}
                onSelect={() => {
                  setRole(option.value);
                  void navigate({ to: option.value === "requester" ? "/tracking" : "/" });
                }}
                className={role === option.value ? "bg-primary/10 font-medium text-primary" : ""}
              >
                {option.label}
              </DropdownMenuItem>
            ))}
          </DropdownMenuContent>
        </DropdownMenu>

        <RequesterNotifications />

        <div className="hidden min-w-0 items-center gap-2 rounded-md border border-border bg-background px-2 py-1.5 sm:flex">
          <div className="flex h-7 w-7 items-center justify-center rounded-full bg-primary/10 text-[11px] font-bold text-primary">
            {(profile?.display_name || user?.email || "U").slice(0, 1).toUpperCase()}
          </div>
          <div className="min-w-0">
            <p className="truncate text-xs font-semibold text-foreground">
              {profile?.display_name || user?.email}
            </p>
            <p className="truncate text-[10px] text-muted-foreground">{user?.email}</p>
          </div>
        </div>

        <button
          onClick={signOut}
          className="flex h-9 w-9 items-center justify-center rounded-md border border-border bg-background text-muted-foreground transition hover:bg-accent hover:text-foreground"
          aria-label="Sign out"
        >
          <LogOut className="h-4 w-4" />
        </button>
      </div>
    </header>
  );
}
