import { createContext, useContext, useState, useCallback, type ReactNode } from "react";
import { fr, type Dict } from "./fr";
import { en } from "./en";

export type Lang = "fr" | "en";
const DICTS: Record<Lang, Dict> = { fr, en };
const LANG_KEY = "klb_lang";

// Pre-auth (login page): the language follows the BROWSER. After login the app
// switches to the user's saved default (see AuthProvider / Login).
function initialLang(): Lang {
  const nav = (navigator.language || (navigator.languages && navigator.languages[0]) || "fr").toLowerCase();
  return nav.startsWith("en") ? "en" : "fr";
}

type I18nCtx = { lang: Lang; t: Dict; setLang: (l: Lang) => void };
const Ctx = createContext<I18nCtx>({ lang: "fr", t: fr, setLang: () => {} });

export function I18nProvider({ children }: { children: ReactNode }) {
  const [lang, setLangState] = useState<Lang>(initialLang);
  const setLang = useCallback((l: Lang) => {
    localStorage.setItem(LANG_KEY, l);
    document.documentElement.lang = l;
    setLangState(l);
  }, []);
  return <Ctx.Provider value={{ lang, t: DICTS[lang], setLang }}>{children}</Ctx.Provider>;
}

export function useI18n() {
  return useContext(Ctx);
}
