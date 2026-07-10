# Colibri Desktop — Frontend (React + TypeScript + Vite)

SPA des 3 parcours (Connexion, Onboarding, Espace Client). Compile en statique
servi par le BFF (`../public`) — donc déploiement Render inchangé. Le JWT reste
côté BFF ; le front ne détient qu'une **session opaque** (en-tête `X-Session`).

## Prérequis
**Node ≥ 18.** Le `node` global de la machine est en v11 → utiliser `node@20` (brew, keg-only) :
```bash
export PATH="/usr/local/opt/node@20/bin:$PATH"   # node -v => v20.x
```

## Développement
```bash
cd CLB_Colibri/DeskTop/frontend
export PATH="/usr/local/opt/node@20/bin:$PATH"
npm install            # une fois
npm run dev            # Vite sur http://localhost:5173 (proxy /api -> BFF :8080)
```
Lancer le BFF en parallèle (autre terminal) :
```bash
cd CLB_Colibri/DeskTop/backend && ORDS_BASE=https://goto.dev.popay.hr/apex/brutus_prod/klb_colibri node server.js
```

## Build (production / Render)
```bash
export PATH="/usr/local/opt/node@20/bin:$PATH"
npm run build          # tsc --noEmit + vite build -> sortie dans ../public
```
Le BFF sert alors la SPA compilée : `node ../backend/server.js` puis http://localhost:8080.

## Structure
```
src/
  lib/api.ts        client BFF (login, otp, logout, me, onboarding, execute)
  lib/session.tsx   AuthContext (session opaque + user)
  i18n/             FR/EN (contexte + dictionnaires)
  components/       Toast (+ à venir)
  screens/
    Login/Login.tsx connexion : mot de passe, 2FA OTP, reset mdp, SSO (visuel), bannière rotative, FR/EN, carte Essayer Colibri
    Landing.tsx     landing authentifiée post-login
  styles/           tokens.css (design system Popay) + app.css
public/assets/      logos, vagues, avatars (officiels — ne pas recréer)
```

## État
- **Phase 6.1 — socle + Login** : fait, buildé, vérifié e2e contre l'ORDS DEV.
- Phase 6.2 (Onboarding) et 6.3 (Espace Client) : à venir.

## Notes
- SSO et « Essayer Colibri » (onboarding) : UI présente, actions en « bientôt » jusqu'aux phases suivantes.
- Écran OTP 2FA et reset mot de passe : câblés au backend (`/api/auth/otp`, `/api/auth/password/*`).
