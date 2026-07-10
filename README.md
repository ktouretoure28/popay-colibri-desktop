# Popay Colibri **Desktop**

SaaS de paie Popay Colibri — version Desktop. Trois parcours : **Connexion**,
souscription **« Essayer Colibri »**, **Espace Client**. Cibles : entreprises
50–200 salariés, Afrique multi-législations (Sénégal, Maroc, Maurice, Côte
d'Ivoire, …).

**API-first** : le backend est livré avant le frontend. **Toute** la donnée
transite par les **API REST ORDS** — aucun accès direct à la base.

## Architecture
```
Frontend ──HTTP──► BFF Node (session opaque, JWT jamais exposé)
                        └──► ORDS /klb_colibri/… (seule porte vers la DB)
                                 └──► klb_dispatch_pkg → packages klb_ par thème
                                          └──► APIs Popay (per_companies, pay_payrolls…)
                                               + tables neuves klb_*_t
```
Patterns répliqués du projet frère **Colibri Paie Mobile** (`../../claude_code/`,
préfixe `clbri_`) : dispatcher générique, sécurité JWT, contexte de session,
module ORDS, BFF Node, déploiement Render. Préfixe ici : **`klb_`**. Aucun objet
existant n'est modifié.

## Arborescence
```
CLB_Colibri/DeskTop/
  db/
    install.sql              # tables → sécurité → thèmes → dispatcher → REST → setup
    tables/                  # KLB_*_T (auth, onboarding, instance, client zone)
    packages/                # sécurité (jwt/auth/otp/session) + thèmes + dispatcher
    rest/KLB_COLIBRI_module.sql
    setup/                   # prérequis idempotents (resp Colibri, admin)
    deploy/                  # README de déploiement + smoke_test.sh
  backend/                   # BFF Node (zéro dépendance) → ORDS klb_colibri
  public/                    # frontend (placeholder ; UI hifi en phase 6)
  docs/api/                  # contrat d'API (générique, login, onboarding, client zone)
  render.yaml                # déploiement Render (free tier)
  Design/                    # prototypes hifi de référence (inchangés)
```

## Statut par phase
| Phase | Contenu | État |
|------|---------|------|
| 1 | Fondations sécurité (JWT, auth, session, dispatcher, module ORDS) | ✅ code |
| 2 | Login + 2FA/OTP + verrouillage + i18n | ✅ code |
| 3 | Onboarding (brouillon, LOV, create-instance, tâches guidées) | ✅ code |
| 4 | Espace Client (overview + sections, gating par rôle) | ✅ code |
| 5 | BFF Node + déploiement Render | ✅ code (BFF testé en local) |
| — | Déploiement DB + smoke REST sur DEV | ⏳ **nécessite le VPN** |
| 6 | Frontend hifi (React + TS recommandé, i18n FR/EN) | ⏭️ à venir |

## Mise en route
1. **Déployer la DB** (VPN requis) : `db/deploy/README.md`.
2. **Vérifier via REST** (ORDS public, sans VPN) : `db/deploy/smoke_test.sh`.
3. **Lancer le BFF** : `backend/README.md`.
4. **Déployer sur Render** : `render.yaml`.

## Contrats à câbler ultérieurement (501)
PDF factures (store/CDN), SSO OIDC/SAML, création user APEX réelle à l'invitation
d'un administrateur, provisioning asynchrone.
