# Colibri Desktop — API générique (2 dispatchers, registre, responsabilités)

Tout l'accès base passe **exclusivement** par les API REST ORDS du module
`KLB_COLIBRI_DESKTOP` (base path `/klb_colibri/`). Frontend → BFF Node → ORDS →
packages `klb_`. Aucun accès direct à la base. **Tout le DML sur les tables
`klb_` passe par les TAPI générées** (`UTIL.OM_TAPIGEN`, convention
`<TABLE sans _T>_TAPI`) ; les lectures sont directes.

## Endpoints
```
POST /klb_colibri/auth/token     -> login (email+password) -> JWT (ou défi 2FA)   [dédié]
POST /klb_colibri/auth/otp       -> vérifie l'OTP (Bearer <mfa_token>) -> JWT       [dédié]
POST /klb_colibri/auth/refresh   -> rafraîchit le JWT (Bearer <refresh_token>)      [dédié]
POST /klb_colibri/public         -> dispatcher PUBLIC  { procedure, params }        (aucun contrôle)
POST /klb_colibri/execute        -> dispatcher SECURED { procedure, params }        (Bearer JWT)
```

## Deux dispatchers
- **PUBLIC** (`klb_public_dispatch_pkg`) : pas de JWT, pas de session. Sert les
  API **génériques** (souscription/onboarding, LOV, reset mot de passe). Les
  procédures de provisioning ouvrent elles-mêmes une session admin.
- **SECURED** (`klb_dispatch_pkg`) : 1) JWT valide → `auth_id` (sinon **401**) ;
  2) **contrôle de responsabilité** via le registre (sinon **403**) ; 3) **init
  session Popay `[COLIBRI]`** — échec ⇒ **500** ; 4) route vers le package thème.

Chaque dispatcher **refuse** une procédure qui n'est pas déclarée de son type
(défense en profondeur).

## Registre — `KLB_API_REGISTRY_T`
`procedure_name` (PK) · `dispatcher` (`PUBLIC`/`SECURED`) · `allowed_resps`
(CSV de responsabilités ; **null = tout utilisateur `[COLIBRI]`**) · `active_flag`.
Seedé à l'install (`setup/KLB_API_REGISTRY_SEED.sql`), pilotable sans redéploiement.

## Responsabilités (rôles = responsabilités Popay)
`[COLIBRI]` (accès de base, requis au login + session) · `[COLIBRI][APPADMIN]`
· `[COLIBRI][FINANCE]` · `[COLIBRI][SUPPORT]` · `[COLIBRI][DATA]` ·
`[COLIBRI][SELFEMP]` / `[COLIBRI][SELFMGR]` (futurs, non mappés).

## Catalogue
**PUBLIC** : `ONB_LEGISLATIONS`, `ONB_GRIDS`, `ONB_PLANS`, `ONB_SPACE_CHECK`,
`ONB_SAVE_DRAFT`, `ONB_GET_DRAFT`, `ONB_CREATE_INSTANCE`, `PWD_RESET_REQUEST`,
`PWD_RESET_VERIFY`.

**SECURED** (responsabilité requise) :
| Procédures | allowed_resps |
|---|---|
| `PING`, `CZ_SESSION`, `CZ_OVERVIEW`, `ONB_TASK_*` | *(null)* → tout `[COLIBRI]` |
| `CZ_COMPANY_GET/SAVE` | `[COLIBRI][APPADMIN],[COLIBRI][FINANCE]` |
| `CZ_PLAN_*`, `CZ_INVOICE_*`, `CZ_CONTRACT_GET` | `[COLIBRI][FINANCE]` |
| `CZ_OPTION_*`, `CZ_ADMIN_*` | `[COLIBRI][APPADMIN]` |
| `CZ_TICKET_*` | `[COLIBRI][SUPPORT]` |
| `CZ_DATA_EXPORT/DELETE` | `[COLIBRI][DATA]` |

## Convention de statut
`200` ok · `201` created · `400` · `401` · `403` (responsabilité) · `404`
(inconnue / mauvais dispatcher / instance absente) · `409` · `423` (verrouillé) ·
`500` (dont échec d'init session) · `501` (à câbler : PDF facture, révocation
responsabilité, SSO).

Chaque procédure thème partage `(p_params clob, p_status out varchar2,
p_message out varchar2)` et écrit son JSON via `apex_json`.
