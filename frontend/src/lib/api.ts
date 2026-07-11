// ────────────────────────────────────────────────────────────────────────
//  BFF client (Colibri Desktop)
// ────────────────────────────────────────────────────────────────────────
// Talks ONLY to the local BFF (same origin via the Vite proxy in dev, same
// host in prod). The opaque session id is sent as X-Session; the JWT never
// reaches the browser.

const SESSION_KEY = "klb_session";

export function getSession(): string | null {
  return sessionStorage.getItem(SESSION_KEY);
}
export function setSession(sid: string | null) {
  if (sid) sessionStorage.setItem(SESSION_KEY, sid);
  else sessionStorage.removeItem(SESSION_KEY);
}

export type ApiResult<T = any> = { ok: boolean; status: number; data: T };

async function post(path: string, body?: unknown, auth = false): Promise<ApiResult> {
  const headers: Record<string, string> = { "Content-Type": "application/json" };
  if (auth) {
    const sid = getSession();
    if (sid) headers["X-Session"] = sid;
  }
  let res: Response;
  try {
    res = await fetch(path, { method: "POST", headers, body: JSON.stringify(body ?? {}) });
  } catch (e) {
    return { ok: false, status: 0, data: { status: "0", message: String(e) } };
  }
  const data = await res.json().catch(() => ({}));
  return { ok: res.ok, status: res.status, data };
}

async function get(path: string, auth = true): Promise<ApiResult> {
  const headers: Record<string, string> = {};
  if (auth) {
    const sid = getSession();
    if (sid) headers["X-Session"] = sid;
  }
  let res: Response;
  try {
    res = await fetch(path, { headers });
  } catch (e) {
    return { ok: false, status: 0, data: { status: "0", message: String(e) } };
  }
  const data = await res.json().catch(() => ({}));
  return { ok: res.ok, status: res.status, data };
}

/* ── Auth ─────────────────────────────────────────────────────────────── */

export function login(email: string, password: string, force2fa?: boolean) {
  return post("/api/auth/login", { email, password, force_2fa: force2fa || undefined });
}
export function verifyOtp(pending: string, code: string) {
  return post("/api/auth/otp", { pending, code });
}
export function logout() {
  return post("/api/auth/logout", {}, true);
}
export function me() {
  return get("/api/auth/me", true);
}

/* ── Password reset (public) ──────────────────────────────────────────── */

export function resetRequest(email: string) {
  return post("/api/auth/password/reset-request", { email });
}
export function resetVerify(reset_token: string, code: string, new_password: string) {
  return post("/api/auth/password/reset-verify", { reset_token, code, new_password });
}

/* ── Onboarding (public dispatcher) ───────────────────────────────────── */

export function onboarding(action: string, params?: unknown) {
  return post("/api/onboarding/" + action, params);
}

/* ── Secured dispatcher ───────────────────────────────────────────────── */

export function execute(procedure: string, params?: unknown) {
  return post("/api/execute", { procedure, params: params ?? {} }, true);
}

/* ── Multi-company ────────────────────────────────────────────────────── */

export type CompanyItem = { comp_id: number; comp_name: string; roles: string[]; is_default?: boolean };

// Companies the connected user may operate on (+ default/active).
export function companies() {
  return get("/api/companies", true);
}
// Switch the active company (also persisted as the user's default).
export function switchCompany(comp_id: number) {
  return post("/api/session/company", { comp_id }, true);
}
