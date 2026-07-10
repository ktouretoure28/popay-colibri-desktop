"use strict";

/**
 * Colibri Desktop BFF configuration.
 * Every value is overridable through environment variables.
 */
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
};
