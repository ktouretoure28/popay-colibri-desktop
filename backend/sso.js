"use strict";

/**
 * Zero-dependency OpenID Connect helper (Google first).
 * Uses only Node built-ins: https (HTTP calls) + crypto (PKCE, RS256 id_token
 * signature verification against the provider JWKS). The client_secret and the
 * provider tokens never leave the BFF.
 */
const https = require("https");
const crypto = require("crypto");

/* ── tiny HTTP(S) helpers ──────────────────────────────────────────────── */
function request(method, url, headers, body) {
  return new Promise((resolve, reject) => {
    const u = new URL(url);
    const req = https.request(
      { method, hostname: u.hostname, path: u.pathname + u.search, port: 443, headers },
      (res) => {
        let data = "";
        res.on("data", (c) => (data += c));
        res.on("end", () => {
          let json = null; try { json = JSON.parse(data); } catch (_) {}
          resolve({ status: res.statusCode, json, text: data });
        });
      }
    );
    req.on("error", reject);
    if (body) req.write(body);
    req.end();
  });
}
const getJson = (url) => request("GET", url, { Accept: "application/json" });
function postForm(url, form) {
  const body = new URLSearchParams(form).toString();
  return request("POST", url, { "Content-Type": "application/x-www-form-urlencoded", "Content-Length": Buffer.byteLength(body) }, body);
}

/* ── PKCE + random ─────────────────────────────────────────────────────── */
const b64url = (buf) => buf.toString("base64").replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const rand = (n = 32) => b64url(crypto.randomBytes(n));
function pkce() {
  const verifier = rand(32);
  const challenge = b64url(crypto.createHash("sha256").update(verifier).digest());
  return { verifier, challenge };
}

/* ── JWKS cache + id_token verification ────────────────────────────────── */
const jwksCache = {}; // url -> { keys, exp }
async function getKey(jwksUrl, kid) {
  const now = Date.now();
  let c = jwksCache[jwksUrl];
  if (!c || c.exp < now) {
    const r = await getJson(jwksUrl);
    if (r.status !== 200 || !r.json || !r.json.keys) throw new Error("JWKS fetch failed");
    c = jwksCache[jwksUrl] = { keys: r.json.keys, exp: now + 3600 * 1000 };
  }
  const jwk = c.keys.find((k) => k.kid === kid);
  if (!jwk) throw new Error("Unknown signing key (kid)");
  return crypto.createPublicKey({ key: jwk, format: "jwk" });
}

// Verifies an OIDC id_token (RS256) and returns its claims. Throws on any issue.
async function verifyIdToken(idToken, { jwksUrl, clientId, issuers, issuerRegex, nonce }) {
  const parts = String(idToken).split(".");
  if (parts.length !== 3) throw new Error("Malformed id_token");
  const header = JSON.parse(Buffer.from(parts[0], "base64"));
  const payload = JSON.parse(Buffer.from(parts[1], "base64"));
  if (header.alg !== "RS256") throw new Error("Unexpected token alg");
  const key = await getKey(jwksUrl, header.kid);
  const ok = crypto.createVerify("RSA-SHA256")
    .update(parts[0] + "." + parts[1])
    .verify(key, Buffer.from(parts[2], "base64url"));
  if (!ok) throw new Error("Invalid id_token signature");
  const issOk = (issuers && issuers.includes(payload.iss)) || (issuerRegex && issuerRegex.test(payload.iss));
  if (!issOk) throw new Error("Bad issuer");
  if (payload.aud !== clientId) throw new Error("Bad audience");
  if (payload.exp && Date.now() / 1000 > payload.exp + 60) throw new Error("Token expired");
  if (nonce && payload.nonce !== nonce) throw new Error("Nonce mismatch");
  return payload;
}

/* ── Short-lived auth-request store (state -> {nonce, verifier}) ───────── */
const flows = new Map();
function putFlow(state, data) {
  flows.set(state, { ...data, exp: Date.now() + 10 * 60 * 1000 });
}
function takeFlow(state) {
  const f = flows.get(state);
  if (!f) return null;
  flows.delete(state);
  if (Date.now() > f.exp) return null;
  return f;
}

module.exports = { getJson, postForm, pkce, rand, verifyIdToken, putFlow, takeFlow, b64url };
