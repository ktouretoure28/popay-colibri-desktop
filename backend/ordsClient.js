"use strict";

/**
 * ────────────────────────────────────────────────────────────────────────
 *  ORDS CLIENT LAYER (Colibri Desktop)
 * ────────────────────────────────────────────────────────────────────────
 * The ONLY module that knows the ORDS URL and how to talk to it. All DB
 * access goes through the ORDS REST API — the backend never connects to
 * Oracle directly (no oracledb driver).
 *
 * Uses the native `https`/`http` modules (zero dependencies).
 */
const https = require("https");
const http = require("http");
const { URL } = require("url");
const config = require("./config");

/**
 * Generic JSON POST to an absolute URL.
 * Resolves { statusCode, json, raw } (json = null when the body is not JSON).
 */
function postJson(absoluteUrl, bodyObj, extraHeaders) {
  return new Promise((resolve, reject) => {
    const u = new URL(absoluteUrl);
    const payload = Buffer.from(JSON.stringify(bodyObj || {}), "utf8");
    const isHttps = u.protocol === "https:";
    const lib = isHttps ? https : http;

    const options = {
      method: "POST",
      hostname: u.hostname,
      port: u.port || (isHttps ? 443 : 80),
      path: u.pathname + u.search,
      headers: Object.assign(
        {
          "Content-Type": "application/json",
          "Content-Length": payload.length,
          Accept: "application/json",
        },
        extraHeaders || {}
      ),
    };
    if (isHttps && config.ordsInsecureTls) options.rejectUnauthorized = false;

    const req = lib.request(options, (res) => {
      let raw = "";
      res.setEncoding("utf8");
      res.on("data", (c) => (raw += c));
      res.on("end", () => {
        let json = null;
        try {
          json = raw ? JSON.parse(raw) : null;
        } catch (_) {
          /* non-JSON response: leave json = null */
        }
        resolve({ statusCode: res.statusCode, json, raw });
      });
    });
    req.on("error", reject);
    req.write(payload);
    req.end();
  });
}

/* ── Auth ─────────────────────────────────────────────────────────────── */

// POST {ordsBase}/auth/token  { email, password, force_2fa? }
function login(email, password, force2fa) {
  const body = { email, password };
  if (force2fa) body.force_2fa = true; // DEV: force the OTP challenge on demand
  return postJson(config.ordsBase + "/auth/token", body);
}

// POST {ordsBase}/auth/otp  { code }  with Authorization: Bearer <mfa_token>
function verifyOtp(code, mfaToken) {
  return postJson(config.ordsBase + "/auth/otp", { code }, { Authorization: "Bearer " + mfaToken });
}

// POST {ordsBase}/auth/refresh  with Authorization: Bearer <refresh_token>
function refresh(refreshToken) {
  return postJson(config.ordsBase + "/auth/refresh", {}, { Authorization: "Bearer " + refreshToken });
}

/* ── Dispatcher (authenticated) ───────────────────────────────────────── */

// POST {ordsBase}/execute  { procedure, params }  with Authorization: Bearer <token>
function execute(procedure, params, token) {
  return postJson(
    config.ordsBase + "/execute",
    { procedure, params: params || {} },
    { Authorization: "Bearer " + token }
  );
}

/* ── Public dispatcher (generic, token-less) ──────────────────────────── */

// POST {ordsBase}/public  { procedure, params }  (no Authorization)
function publicCall(procedure, params) {
  return postJson(config.ordsBase + "/public", { procedure, params: params || {} });
}

module.exports = { postJson, login, verifyOtp, refresh, execute, publicCall };
