import { createContext, useContext, useState, useEffect, useCallback, type ReactNode } from "react";
import * as api from "./api";
import { useI18n, type Lang } from "../i18n";

export type User = {
  user_id?: number;
  email?: string;
  comp_id?: number;
  comp_name?: string;
  responsibility?: string;
} | null;

type AuthCtx = {
  user: User;
  ready: boolean;             // initial session check done
  signIn: (session: string, user: User) => void;
  signOut: () => Promise<void>;
};

const Ctx = createContext<AuthCtx>({
  user: null,
  ready: false,
  signIn: () => {},
  signOut: async () => {},
});

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User>(null);
  const [ready, setReady] = useState(false);
  const { setLang } = useI18n();

  // Restore an existing opaque session on load (survives refresh within the tab).
  useEffect(() => {
    (async () => {
      if (api.getSession()) {
        const r = await api.me();
        if (r.ok && r.data?.user) {
          setUser(r.data.user);
          if (r.data.lang === "fr" || r.data.lang === "en") setLang(r.data.lang as Lang); // user's default language
        } else api.setSession(null);
      }
      setReady(true);
    })();
  }, []);

  const signIn = useCallback((session: string, u: User) => {
    api.setSession(session);
    setUser(u);
  }, []);

  const signOut = useCallback(async () => {
    try { await api.logout(); } catch { /* ignore */ }
    api.setSession(null);
    setUser(null);
  }, []);

  return <Ctx.Provider value={{ user, ready, signIn, signOut }}>{children}</Ctx.Provider>;
}

export function useAuth() {
  return useContext(Ctx);
}
