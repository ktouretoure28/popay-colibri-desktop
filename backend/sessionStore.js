"use strict";

/**
 * Local in-memory sessions + pending-2FA challenges.
 * The frontend only ever receives an OPAQUE id; the real ORDS JWT (and the
 * refresh token, and the MFA challenge token) stay here, server-side, and
 * never leave the backend.
 */
const crypto = require("crypto");
const config = require("./config");

const sessions = new Map(); // sid  -> { token, refreshToken, ... , user }
const pending = new Map();   // pid  -> { mfaToken, expiresAt }

function randomId() {
  return crypto.randomBytes(24).toString("hex");
}

/* ── Established sessions ──────────────────────────────────────────────── */

/**
 * Create a session from an ORDS login/otp success response.
 * @param {object} ords  { token, refresh_token, expires_in, user }
 * @returns {string} opaque sid
 */
function create(ords) {
  const sid = randomId();
  const now = Date.now();
  const expiresInMs = (parseInt(ords.expires_in, 10) || config.sessionTtlSec) * 1000;
  sessions.set(sid, {
    token: ords.token,
    // Tolerate both spellings across the two ORDS modules.
    refreshToken: ords.refresh_token || ords.reflesh_token || null,
    tokenExpiresAt: now + expiresInMs,
    sessionExpiresAt: now + config.sessionTtlSec * 1000,
    user: ords.user || null,
    // Multi-company: the ACTIVE company (comp_id) is a per-session dimension,
    // NOT encoded in the token. Injected as "_comp_id" on each /execute call.
    activeCompId: null,
    createdAt: now,
  });
  return sid;
}

function get(sid) {
  if (!sid) return null;
  const s = sessions.get(sid);
  if (!s) return null;
  if (Date.now() > s.sessionExpiresAt) {
    sessions.delete(sid);
    return null;
  }
  return s;
}

function setActiveComp(sid, compId) {
  const s = sessions.get(sid);
  if (!s) return;
  s.activeCompId = (compId === null || compId === undefined) ? null : compId;
}

function updateToken(sid, token, expiresInSec) {
  const s = sessions.get(sid);
  if (!s) return;
  s.token = token;
  s.tokenExpiresAt = Date.now() + (parseInt(expiresInSec, 10) || config.sessionTtlSec) * 1000;
}

function destroy(sid) {
  sessions.delete(sid);
}

/* ── Pending 2FA challenges ────────────────────────────────────────────── */

/**
 * Stash the MFA challenge token from a login that returned otp_required.
 * @returns {string} opaque pending id handed to the frontend
 */
function createPending(mfaToken) {
  const pid = randomId();
  pending.set(pid, { mfaToken, expiresAt: Date.now() + config.mfaTtlSec * 1000 });
  return pid;
}

function getPending(pid) {
  if (!pid) return null;
  const p = pending.get(pid);
  if (!p) return null;
  if (Date.now() > p.expiresAt) {
    pending.delete(pid);
    return null;
  }
  return p;
}

function destroyPending(pid) {
  pending.delete(pid);
}

module.exports = {
  create, get, updateToken, destroy, setActiveComp,
  createPending, getPending, destroyPending,
};
