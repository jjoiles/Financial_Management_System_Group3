import type { UserRole } from "./mock-data";

/** Presentation choices only; database roles remain the source of authorization. */
export function getAvailablePortalViews(roles: readonly UserRole[]): UserRole[] {
  const views = [...new Set(roles)];
  if (views.includes("admin") && !views.includes("requester")) views.push("requester");
  return views;
}

export function resolvePortalView(roles: readonly UserRole[], selected: UserRole | null): UserRole {
  const views = getAvailablePortalViews(roles);
  if (selected && views.includes(selected)) return selected;
  return roles[0] ?? "requester";
}