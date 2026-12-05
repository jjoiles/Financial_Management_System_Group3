import { createContext, useContext, useState, type ReactNode } from "react";
import { useAuth } from "@/lib/auth-context";
import type { UserRole } from "./mock-data";
import { getAvailablePortalViews, resolvePortalView } from "./portal-views";

interface AppContextType {
  role: UserRole;
  setRole: (role: UserRole) => void;
}

const AppContext = createContext<AppContextType>({
  role: "requester",
  setRole: () => {},
});

export function AppProvider({ children }: { children: ReactNode }) {
  const { roles, user } = useAuth();
  const [selection, setSelection] = useState<{ userId: string; role: UserRole } | null>(null);
  const role = resolvePortalView(roles, selection?.userId === user?.id ? selection?.role ?? null : null);
  const setRole = (nextRole: UserRole) => {
    if (!user || !getAvailablePortalViews(roles).includes(nextRole)) return;
    setSelection({ userId: user.id, role: nextRole });
  };

  return <AppContext.Provider value={{ role, setRole }}>{children}</AppContext.Provider>;
}

export function useAppContext() {
  return useContext(AppContext);
}
