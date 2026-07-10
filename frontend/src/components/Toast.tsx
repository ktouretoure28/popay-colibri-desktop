import { createContext, useContext, useState, useCallback, useRef, type ReactNode } from "react";

type ToastKind = "info" | "success" | "error";
type ToastState = { msg: string; kind: ToastKind } | null;
type ToastCtx = { show: (msg: string, kind?: ToastKind) => void };

const Ctx = createContext<ToastCtx>({ show: () => {} });

export function ToastProvider({ children }: { children: ReactNode }) {
  const [toast, setToast] = useState<ToastState>(null);
  const timer = useRef<number | undefined>(undefined);

  const show = useCallback((msg: string, kind: ToastKind = "info") => {
    window.clearTimeout(timer.current);
    setToast({ msg, kind });
    timer.current = window.setTimeout(() => setToast(null), 3200);
  }, []);

  return (
    <Ctx.Provider value={{ show }}>
      {children}
      {toast && (
        <div className={`klb-toast klb-toast--${toast.kind}`} role="status">
          {toast.msg}
        </div>
      )}
    </Ctx.Provider>
  );
}

export function useToast() {
  return useContext(Ctx);
}
