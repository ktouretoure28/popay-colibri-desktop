"use strict";

/**
 * ────────────────────────────────────────────────────────────────────────
 *  COLIBRI DESKTOP — BFF (Backend For Frontend)
 * ────────────────────────────────────────────────────────────────────────
 * Zero-dependency HTTP server (native modules only). It exposes a clean API
 * to the desktop frontend and relays EVERYTHING to Oracle through the ORDS
 * REST module (ordsClient.js). The backend never connects to the DB directly.
 *
 * The ORDS JWT / refresh token / MFA challenge token NEVER leave the backend:
 * the frontend only ever holds an opaque session id (or a pending-2FA id).
 *
 * Public routes (pre-auth):
 *   POST /api/auth/login              { email, password }
 *        -> 200 { session, user }                     (no 2FA)
 *        -> 200 { otp_required:true, pending }        (2FA enabled)
 *   POST /api/auth/otp                { pending, code } -> 200 { session, user }
 *   POST /api/auth/logout             (X-Session)       -> 204
 *   GET  /api/auth/me                 (X-Session)       -> { user }
 *   POST /api/onboarding/:action      -> relayed to ORDS onboarding/:action
 *   GET  /api/health
 *
 * Authenticated route (opaque session -> ORDS Bearer JWT):
 *   POST /api/execute                 { procedure, params }  (X-Session)
 */
const http = require("http");
const fs = require("fs");
const nodePath = require("path");
const config = require("./config");
const ords = require("./ordsClient");
const sessions = require("./sessionStore");
const sso = require("./sso");

// Frontend pages live in ../public (kept separate from backend sources).
const STATIC_DIR = nodePath.join(__dirname, "..", "public");
const MIME = {
  ".html": "text/html; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".svg": "image/svg+xml",
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".ico": "image/x-icon",
};

// Public (generic) actions -> dispatcher procedure names (whitelist).
const PUBLIC_ACTIONS = {
  "legislations": "ONB_LEGISLATIONS",
  "grids": "ONB_GRIDS",
  "plans": "ONB_PLANS",
  "space-check": "ONB_SPACE_CHECK",
  "save-draft": "ONB_SAVE_DRAFT",
  "get-draft": "ONB_GET_DRAFT",
  "create-instance": "ONB_CREATE_INSTANCE",
  "password/reset-request": "PWD_RESET_REQUEST",
  "password/reset-verify": "PWD_RESET_VERIFY",
};

/* ── HTTP helpers ──────────────────────────────────────────────────────── */

function cors(req, res) {
  const origin = req.headers.origin || "*";
  res.setHeader("Access-Control-Allow-Origin", origin);
  res.setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, X-Session");
  res.setHeader("Vary", "Origin");
}

function sendJson(res, statusCode, obj) {
  const body = Buffer.from(JSON.stringify(obj), "utf8");
  res.writeHead(statusCode, {
    "Content-Type": "application/json; charset=utf-8",
    "Content-Length": body.length,
  });
  res.end(body);
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let raw = "";
    req.on("data", (c) => {
      raw += c;
      if (raw.length > 2e6) req.destroy(); // 2 MB guard
    });
    req.on("end", () => {
      if (!raw) return resolve({});
      try {
        resolve(JSON.parse(raw));
      } catch (_) {
        reject(new Error("invalid json"));
      }
    });
    req.on("error", reject);
  });
}

/* ── Auth routes ───────────────────────────────────────────────────────── */

async function handleLogin(req, res) {
  let body;
  try {
    body = await readBody(req);
  } catch (_) {
    return sendJson(res, 400, { status: "400", message: "Invalid request." });
  }
  const email = (body.email || "").trim();
  const password = body.password || "";
  if (!email || !password) {
    return sendJson(res, 400, { status: "400", message: "E-mail and password are required." });
  }

  let r;
  try {
    r = await ords.login(email, password, body.force_2fa === true || body.force_2fa === "true");
  } catch (err) {
    return sendJson(res, 502, { status: "502", message: "Authentication service unreachable (ORDS).", detail: String(err.message || err) });
  }

  const j = r.json || {};

  // 2FA branch: ORDS returned an OTP challenge instead of a token.
  if (r.statusCode === 200 && j.otp_required && j.mfa_token) {
    const pid = sessions.createPending(j.mfa_token);
    const out = { status: "200", otp_required: true, pending: pid };
    if (j.dev_otp) out.dev_otp = j.dev_otp; // DEV convenience only
    return sendJson(res, 200, out);
  }

  // Normal branch: token issued.
  if (r.statusCode === 200 && j.token) {
    const sid = sessions.create(j);
    const comp = await resolveCompanies(sid);
    return sendJson(res, 200, withCompanyHints({ status: "200", user: j.user || null, session: sid }, comp));
  }

  const code = r.statusCode || 500;
  return sendJson(res, code, { status: String(code), message: j.message || "Login failed." });
}

async function handleOtp(req, res) {
  let body;
  try {
    body = await readBody(req);
  } catch (_) {
    return sendJson(res, 400, { status: "400", message: "Invalid request." });
  }
  const p = sessions.getPending(body.pending);
  if (!p) {
    return sendJson(res, 401, { status: "401", message: "Verification session expired. Please log in again." });
  }
  const code = (body.code || "").trim();
  if (!code) {
    return sendJson(res, 400, { status: "400", message: "Verification code is required." });
  }

  let r;
  try {
    r = await ords.verifyOtp(code, p.mfaToken);
  } catch (err) {
    return sendJson(res, 502, { status: "502", message: "Authentication service unreachable (ORDS).", detail: String(err.message || err) });
  }

  const j = r.json || {};
  if (r.statusCode === 200 && j.token) {
    sessions.destroyPending(body.pending);
    const sid = sessions.create(j);
    const comp = await resolveCompanies(sid);
    return sendJson(res, 200, withCompanyHints({ status: "200", user: j.user || null, session: sid }, comp));
  }
  const code2 = r.statusCode || 500;
  return sendJson(res, code2, { status: String(code2), message: j.message || "Verification failed." });
}

function handleLogout(req, res) {
  const sid = req.headers["x-session"];
  if (sid) sessions.destroy(sid);
  res.writeHead(204);
  res.end();
}

function handleMe(req, res) {
  const s = sessions.get(req.headers["x-session"]);
  if (!s) return sendJson(res, 401, { status: "401", message: "Session expired." });
  return sendJson(res, 200, { status: "200", user: s.user, lang: s.lang || null });
}

/* ── Public dispatcher passthrough (generic, token-less) ───────────────── */

async function handlePublic(req, res, action) {
  const procedure = PUBLIC_ACTIONS[action];
  if (!procedure) {
    return sendJson(res, 404, { status: "404", message: "Unknown public action." });
  }
  let body;
  try {
    body = await readBody(req);
  } catch (_) {
    return sendJson(res, 400, { status: "400", message: "Invalid request." });
  }
  let r;
  try {
    r = await ords.publicCall(procedure, body);
  } catch (err) {
    return sendJson(res, 502, { status: "502", message: "ORDS service unreachable.", detail: String(err.message || err) });
  }
  return sendJson(res, r.statusCode || 500, r.json || { status: String(r.statusCode || 500) });
}

/* ── Authenticated dispatcher passthrough ──────────────────────────────── */

async function runProcedure(sid, procedure, params) {
  const s = sessions.get(sid);
  if (!s) return { authError: true };

  // Multi-company: inject the session's ACTIVE company as a reserved key the
  // secured dispatcher reads. The token stays company-agnostic.
  const p = (s.activeCompId !== null && s.activeCompId !== undefined)
    ? Object.assign({}, params, { _comp_id: s.activeCompId })
    : params;

  let r = await ords.execute(procedure, p, s.token);
  if (r.statusCode === 401 && s.refreshToken) {
    const rf = await ords.refresh(s.refreshToken);
    if (rf.statusCode === 200 && rf.json && rf.json.token) {
      sessions.updateToken(sid, rf.json.token, rf.json.expires_in);
      r = await ords.execute(procedure, p, rf.json.token);
    }
  }
  return { authError: false, r };
}

// Resolve the user's companies right after login and set the active company
// when it can be determined (default preference or a single company). Returns
// the CZ_MY_COMPANIES payload (or null on failure).
async function resolveCompanies(sid) {
  try {
    const rc = await runProcedure(sid, "CZ_MY_COMPANIES", {});
    if (rc.authError || !rc.r || rc.r.statusCode !== 200) return null;
    const j = rc.r.json || {};
    if (j.active_comp_id !== null && j.active_comp_id !== undefined) {
      sessions.setActiveComp(sid, j.active_comp_id);
    }
    const s = sessions.get(sid);
    if (s && j.lang) s.lang = j.lang; // user's default language (applied on login)
    return j;
  } catch (_) {
    return null;
  }
}

// Attach the multi-company hints to a login/otp success payload.
function withCompanyHints(out, comp) {
  if (!comp) return out;
  out.companies_count = comp.count;
  out.active_comp_id = (comp.active_comp_id === undefined) ? null : comp.active_comp_id;
  out.company_choice_required = (comp.count > 1 && (comp.active_comp_id === null || comp.active_comp_id === undefined));
  out.lang = comp.lang || null; // user's default language
  return out;
}

async function handleExecute(req, res) {
  const sid = req.headers["x-session"];
  if (!sessions.get(sid)) {
    return sendJson(res, 401, { status: "401", message: "Session expired." });
  }
  let body;
  try {
    body = await readBody(req);
  } catch (_) {
    return sendJson(res, 400, { status: "400", message: "Invalid request." });
  }
  if (!body.procedure) {
    return sendJson(res, 400, { status: "400", message: "Missing procedure." });
  }
  let out;
  try {
    out = await runProcedure(sid, body.procedure, body.params || {});
  } catch (err) {
    return sendJson(res, 502, { status: "502", message: "ORDS service unreachable.", detail: String(err.message || err) });
  }
  // Keep the session's cached language in sync when the user changes it.
  if (String(body.procedure).toUpperCase() === "CZ_MYTHEME_SET" && body.params && body.params.lang && out.r && out.r.statusCode === 200) {
    const s = sessions.get(sid); if (s) s.lang = body.params.lang;
  }
  if (out.authError) {
    return sendJson(res, 401, { status: "401", message: "Session expired." });
  }
  return sendJson(res, out.r.statusCode || 500, out.r.json || { status: String(out.r.statusCode || 500) });
}

/* ── Multi-company routes ──────────────────────────────────────────────── */

// GET /api/companies -> the companies the user may operate on (+ default/active).
async function handleCompanies(req, res) {
  const sid = req.headers["x-session"];
  if (!sessions.get(sid)) {
    return sendJson(res, 401, { status: "401", message: "Session expired." });
  }
  let out;
  try {
    out = await runProcedure(sid, "CZ_MY_COMPANIES", {});
  } catch (err) {
    return sendJson(res, 502, { status: "502", message: "ORDS service unreachable.", detail: String(err.message || err) });
  }
  if (out.authError) return sendJson(res, 401, { status: "401", message: "Session expired." });
  // Keep the session's active company in sync with the resolved value.
  const j = out.r.json || {};
  if (out.r.statusCode === 200 && j.active_comp_id !== null && j.active_comp_id !== undefined) {
    sessions.setActiveComp(sid, j.active_comp_id);
  }
  return sendJson(res, out.r.statusCode || 500, j);
}

// POST /api/session/company { comp_id } -> switch + persist as the default.
async function handleSwitchCompany(req, res) {
  const sid = req.headers["x-session"];
  if (!sessions.get(sid)) {
    return sendJson(res, 401, { status: "401", message: "Session expired." });
  }
  let body;
  try {
    body = await readBody(req);
  } catch (_) {
    return sendJson(res, 400, { status: "400", message: "Invalid request." });
  }
  const compId = body.comp_id;
  if (compId === null || compId === undefined) {
    return sendJson(res, 400, { status: "400", message: "comp_id is required." });
  }
  let out;
  try {
    // Persist as default (also validates the user is authorised on comp_id).
    out = await runProcedure(sid, "CZ_SET_DEFAULT_COMPANY", { comp_id: compId });
  } catch (err) {
    return sendJson(res, 502, { status: "502", message: "ORDS service unreachable.", detail: String(err.message || err) });
  }
  if (out.authError) return sendJson(res, 401, { status: "401", message: "Session expired." });
  if (out.r.statusCode === 200) {
    sessions.setActiveComp(sid, compId);   // becomes the active company for this session
  }
  return sendJson(res, out.r.statusCode || 500, out.r.json || { status: String(out.r.statusCode || 500) });
}

/* ── SSO (OpenID Connect) ──────────────────────────────────────────────── */

function ssoConfigured(provider) {
  const c = config.sso[provider];
  return !!(c && c.clientId && c.clientSecret);
}
function originOf(req) {
  const proto = req.headers["x-forwarded-proto"] || "http";
  return config.publicOrigin || (proto + "://" + req.headers.host);
}
function redirectUri(provider, req) {
  const c = config.sso[provider];
  return c.redirectUri || (originOf(req) + "/api/auth/sso/" + provider + "/callback");
}

// GET /api/auth/sso/providers -> the configured providers (front enables those).
function handleSsoProviders(req, res) {
  return sendJson(res, 200, { status: "200", providers: Object.keys(config.sso).filter(ssoConfigured) });
}

// GET /api/auth/sso/:provider/start -> 302 to the provider consent screen.
function handleSsoStart(req, res, provider) {
  const c = config.sso[provider];
  if (!ssoConfigured(provider)) return sendJson(res, 404, { status: "404", message: "SSO provider not configured." });
  const { verifier, challenge } = sso.pkce();
  const state = sso.rand(24), nonce = sso.rand(24);
  const ruri = redirectUri(provider, req);
  sso.putFlow(state, { provider, verifier, nonce, redirect: ruri });
  const p = new URLSearchParams({
    client_id: c.clientId, redirect_uri: ruri, response_type: "code", scope: c.scope,
    state, nonce, code_challenge: challenge, code_challenge_method: "S256",
    access_type: "online", prompt: "select_account",
  });
  res.writeHead(302, { Location: c.authUrl + "?" + p.toString() });
  res.end();
}

// GET /api/auth/sso/:provider/callback -> verify, backend login, session, redirect to SPA.
async function handleSsoCallback(req, res, provider) {
  const c = config.sso[provider];
  const u = new URL(req.url, "http://localhost");
  const code = u.searchParams.get("code"), state = u.searchParams.get("state");
  const fail = (why, detail) => {
    console.error("[SSO " + provider + "] fail=" + why + (detail ? " :: " + detail : ""));
    res.writeHead(302, { Location: "/#/login?sso_error=" + encodeURIComponent(why) }); res.end();
  };
  try {
    const flow = sso.takeFlow(state);
    if (!flow || flow.provider !== provider) return fail("state");
    if (!code) return fail("nocode");
    const tok = await sso.postForm(c.tokenUrl, {
      code, client_id: c.clientId, client_secret: c.clientSecret,
      redirect_uri: flow.redirect, grant_type: "authorization_code", code_verifier: flow.verifier,
    });
    if (tok.status !== 200 || !tok.json || !tok.json.id_token) {
      return fail("exchange", "status=" + tok.status + " body=" + String(tok.text).slice(0, 300));
    }
    let claims;
    try {
      claims = await sso.verifyIdToken(tok.json.id_token, { jwksUrl: c.jwksUrl, clientId: c.clientId, issuers: c.issuers, issuerRegex: c.issuerRegex, nonce: flow.nonce });
    } catch (e) { return fail("verify", String(e.message || e)); }

    // Provider-specific identity extraction.
    let email, emailVerified;
    if (provider === "microsoft") {
      // Entra: email may be in email/preferred_username/upn. Work/school accounts
      // (org tenant, not the personal-MSA tenant) have org-controlled = verified emails.
      email = claims.email || claims.preferred_username || claims.upn;
      const MSA = "9188040d-6c67-4c5b-b112-36a304b66dad";
      emailVerified = !!email && !!claims.tid && claims.tid !== MSA;
    } else {
      email = claims.email;
      emailVerified = claims.email_verified === true || claims.email_verified === "true";
    }
    console.error("[SSO " + provider + "] claims: email=" + email + " verified=" + emailVerified + " sub=" + claims.sub);
    const r = await ords.publicCall("ONB_SSO_LOGIN", { provider, subject: claims.sub, email, email_verified: emailVerified });
    const j = r.json || {};
    if (r.statusCode !== 200 || !j.token) {
      return fail("denied", "ords=" + r.statusCode + " msg=" + (j.message || "") );
    }
    const sid = sessions.create(j);
    await resolveCompanies(sid);
    res.writeHead(302, { Location: "/#/sso?s=" + encodeURIComponent(sid) });
    res.end();
  } catch (e) {
    return fail("server", String(e && e.message || e));
  }
}

/* ── Static files ──────────────────────────────────────────────────────── */

function serveStatic(req, res, urlPath) {
  const rel = decodeURIComponent(urlPath === "/" ? "/index.html" : urlPath);
  const filePath = nodePath.normalize(nodePath.join(STATIC_DIR, rel));
  if (filePath !== STATIC_DIR && !filePath.startsWith(STATIC_DIR + nodePath.sep)) {
    return sendJson(res, 403, { status: "403", message: "Access denied." });
  }
  fs.readFile(filePath, (err, data) => {
    if (err) return sendJson(res, 404, { status: "404", message: "File not found." });
    const ext = nodePath.extname(filePath).toLowerCase();
    const type = MIME[ext] || "application/octet-stream";
    // index.html must never be cached (it references content-hashed assets that
    // change on every build). Hashed assets under /assets are immutable → cache long.
    const cache = ext === ".html"
      ? "no-cache, no-store, must-revalidate"
      : (rel.startsWith("/assets/") ? "public, max-age=31536000, immutable" : "no-cache");
    res.writeHead(200, { "Content-Type": type, "Content-Length": data.length, "Cache-Control": cache });
    res.end(data);
  });
}

/* ── Server ────────────────────────────────────────────────────────────── */

const server = http.createServer(async (req, res) => {
  cors(req, res);
  if (req.method === "OPTIONS") {
    res.writeHead(204);
    return res.end();
  }

  const parsed = new URL(req.url, "http://localhost");
  const pathname = parsed.pathname;

  if (req.method === "GET" && pathname === "/api/health") {
    return sendJson(res, 200, { status: "200", ords: config.ordsBase });
  }
  if (req.method === "POST" && pathname === "/api/auth/login") return handleLogin(req, res);
  if (req.method === "POST" && pathname === "/api/auth/otp") return handleOtp(req, res);
  if (req.method === "POST" && pathname === "/api/auth/logout") return handleLogout(req, res);
  if (req.method === "GET" && pathname === "/api/auth/me") return handleMe(req, res);
  if (req.method === "GET" && pathname === "/api/companies") return handleCompanies(req, res);
  if (req.method === "POST" && pathname === "/api/session/company") return handleSwitchCompany(req, res);
  if (req.method === "GET" && pathname === "/api/auth/sso/providers") return handleSsoProviders(req, res);
  {
    const m = pathname.match(/^\/api\/auth\/sso\/([a-z]+)\/(start|callback)$/);
    if (req.method === "GET" && m) {
      return m[2] === "start" ? handleSsoStart(req, res, m[1]) : handleSsoCallback(req, res, m[1]);
    }
  }

  if (req.method === "POST" && pathname.startsWith("/api/onboarding/")) {
    return handlePublic(req, res, pathname.slice("/api/onboarding/".length));
  }
  if (req.method === "POST" && pathname.startsWith("/api/auth/password/")) {
    return handlePublic(req, res, "password/" + pathname.slice("/api/auth/password/".length));
  }

  if (req.method === "POST" && pathname === "/api/execute") return handleExecute(req, res);

  if (req.method === "GET" && !pathname.startsWith("/api/")) {
    return serveStatic(req, res, pathname);
  }

  return sendJson(res, 404, { status: "404", message: "Unknown route." });
});

server.listen(config.port, () => {
  console.log("Colibri Desktop BFF listening on http://localhost:" + config.port);
  console.log("-> relaying to ORDS: " + config.ordsBase);
});
