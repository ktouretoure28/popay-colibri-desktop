"use strict";

/**
 * Colibri Desktop BFF configuration.
 * Every value is overridable through environment variables.
 *
 * Local convenience: if backend/sso.local.json exists (gitignored), its keys are
 * loaded into process.env when not already set — so `node server.js` picks up
 * local SSO secrets without exporting them. On Render, use real env vars.
 */
try {
  const localSecrets = require("./sso.local.json");
  for (const k of Object.keys(localSecrets)) {
    if (!process.env[k]) process.env[k] = localSecrets[k];
  }
} catch (_) { /* no local secrets file — fine */ }

// Microsoft Entra ID tenant: a tenant GUID (single-tenant) or "common" /
// "organizations" (multi-tenant). Drives the authority URLs + issuer check.
const msTenant = process.env.MICROSOFT_TENANT || "common";
const msTenantIsGuid = /^[0-9a-fA-F-]{36}$/.test(msTenant);

module.exports = {
  // Local listening port (what the frontend calls).
  port: parseInt(process.env.PORT || "8080", 10),

  // Root of the Colibri Desktop ORDS module.
  //   login      -> {ordsBase}/auth/token
  //   otp        -> {ordsBase}/auth/otp
  //   refresh    -> {ordsBase}/auth/refresh
  //   dispatcher -> {ordsBase}/execute
  //   onboarding -> {ordsBase}/onboarding/*
  ordsBase:
    process.env.ORDS_BASE ||
    "https://goto.dev.popay.hr/apex/brutus_prod/klb_colibri",

  // Local opaque-session lifetime, in seconds.
  sessionTtlSec: parseInt(process.env.SESSION_TTL_SEC || "43200", 10), // 12 h

  // Pending-2FA challenge lifetime, in seconds (mfa_token held server-side).
  mfaTtlSec: parseInt(process.env.MFA_TTL_SEC || "600", 10), // 10 min

  // DEV ONLY: skip ORDS TLS certificate verification.
  ordsInsecureTls: process.env.ORDS_INSECURE_TLS === "1",

  // Public origin of the app (for building SSO redirect URIs). Defaults to the
  // request's own host when not set.
  publicOrigin: process.env.PUBLIC_ORIGIN || "",

  // ── SSO / OpenID Connect providers (secrets ONLY from env) ──────────────
  sso: {
    google: {
      clientId: process.env.GOOGLE_CLIENT_ID || "",
      clientSecret: process.env.GOOGLE_CLIENT_SECRET || "",
      // Defaults to <origin>/api/auth/sso/google/callback when empty.
      redirectUri: process.env.GOOGLE_REDIRECT_URI || "",
      authUrl: "https://accounts.google.com/o/oauth2/v2/auth",
      tokenUrl: "https://oauth2.googleapis.com/token",
      jwksUrl: "https://www.googleapis.com/oauth2/v3/certs",
      issuers: ["https://accounts.google.com", "accounts.google.com"],
      scope: "openid email profile",
    },
    microsoft: {
      clientId: process.env.MICROSOFT_CLIENT_ID || "",
      clientSecret: process.env.MICROSOFT_CLIENT_SECRET || "",
      redirectUri: process.env.MICROSOFT_REDIRECT_URI || "",
      tenant: msTenant,
      authUrl: "https://login.microsoftonline.com/" + msTenant + "/oauth2/v2.0/authorize",
      tokenUrl: "https://login.microsoftonline.com/" + msTenant + "/oauth2/v2.0/token",
      jwksUrl: "https://login.microsoftonline.com/" + msTenant + "/discovery/v2.0/keys",
      // Single-tenant: exact issuer. Multi-tenant (common/organizations): the
      // issuer carries the signed-in user's tenant GUID -> match by pattern.
      issuers: msTenantIsGuid ? ["https://login.microsoftonline.com/" + msTenant + "/v2.0"] : [],
      issuerRegex: msTenantIsGuid ? null : /^https:\/\/login\.microsoftonline\.com\/[0-9a-f-]+\/v2\.0$/,
      scope: "openid email profile",
    },
  },
};
