# Colibri Desktop — BFF (Backend For Frontend)

Serveur HTTP **sans dépendance** (modules Node natifs). Il expose une API propre
au frontend et **relaie tout vers ORDS** (`klb_colibri`). Il ne se connecte
jamais à Oracle directement (pas de driver `oracledb`).

Le JWT / refresh / mfa_token **ne sortent jamais** du backend : le frontend ne
détient qu'un identifiant de session opaque (`session`) ou de challenge 2FA
(`pending`).

## Lancer en local
```bash
cd CLB_Colibri/DeskTop/backend
PORT=8080 ORDS_BASE=https://goto.dev.popay.hr/apex/brutus_prod/klb_colibri npm start
# puis http://localhost:8080  (page /public/index.html + /api/health)
```
ORDS étant public, le BFF fonctionne sans VPN — mais les appels renverront des
erreurs tant que le module DB `klb_colibri` n'est pas déployé (cf.
`../db/deploy/README.md`).

## Endpoints
| Méthode | Route | Rôle |
|--------|-------|------|
| POST | `/api/auth/login` | `{email,password}` → `{session,user}` ou `{otp_required,pending}` |
| POST | `/api/auth/otp` | `{pending,code}` → `{session,user}` |
| POST | `/api/auth/logout` | en-tête `X-Session` → 204 |
| GET  | `/api/auth/me` | en-tête `X-Session` → `{user}` |
| POST | `/api/onboarding/:action` | relais pré-auth vers ORDS `onboarding/:action` |
| POST | `/api/execute` | `{procedure,params}` + `X-Session` (Espace Client, tâches) |
| GET  | `/api/health` | `{status, ords}` |

Rafraîchissement JWT automatique : si ORDS répond 401 sur `/execute` et qu'un
refresh token existe, le BFF rejoue après refresh.

## Variables d'environnement
`PORT` (injecté par Render) · `ORDS_BASE` · `SESSION_TTL_SEC` (défaut 12 h) ·
`MFA_TTL_SEC` (défaut 10 min) · `ORDS_INSECURE_TLS=1` (DEV seulement).

## Déploiement Render (gratuit)
Voir `../render.yaml` (rootDir = `CLB_Colibri/DeskTop/backend`, `npm install`,
`node server.js`, healthcheck `/api/health`). Une fois poussé sur le repo Git,
créer un *Blueprint* Render pointant sur ce `render.yaml` → URL publique à
partager aux collègues.
