# Login & 2FA — Colibri Desktop

## POST /klb_colibri/auth/token
Corps : `{ "email": "...", "password": "..." }`

Validation (`klb_auth_pkg.authentifier`, calqué sur le mobile) :
- verrouillage : 5 échecs / 15 min → **423** ;
- l'utilisateur existe dans `wwv_flow_users` et le mot de passe est valide
  (via `per_tm_ma_clocking_interface_pkg.init_user_session`) ;
- il possède la responsabilité **Colibri** (sinon **403**), compagnie résolue
  (1 attendue, sinon la première) ;
- trace dans `klb_authentication_t`.

Réponses :
- **200 sans 2FA** :
  ```json
  { "status":"200", "token":"<jwt>", "refresh_token":"<jwt>",
    "expires_in":30000,
    "user":{ "user_id":.., "email":"..", "comp_id":.., "comp_name":"..", "responsibility":"Colibri" } }
  ```
- **200 avec 2FA activée** (challenge) :
  ```json
  { "status":"200", "otp_required":true, "mfa_token":"<jwt court>", "expires_in":600 }
  ```
  (`dev_otp` est ajouté en DEV pour faciliter les tests.)
- **401** identifiants · **403** pas d'accès Colibri · **423** verrouillé · **500**.

## POST /klb_colibri/auth/otp
En-tête : `Authorization: Bearer <mfa_token>` · Corps : `{ "code": "123456" }`

`klb_otp_pkg.verify_otp` : vérifie le code (haché SHA-256 salé par `auth_id`,
`standard_hash`), expiration 10 min, max 5 essais. Succès → émet les JWT
d'accès/refresh (même enveloppe que ci-dessus). **403** code faux · **401**
session de vérif expirée · **423** trop d'essais.

## POST /klb_colibri/auth/refresh
En-tête : `Authorization: Bearer <refresh_token>` → `{ status, token, expires_in }`.

## SSO (contrat — 501)
SSO OIDC/SAML (Microsoft Entra, Google Workspace) : endpoint à ajouter
(`auth/sso`), contrat défini, câblage ultérieur (IdP).

## i18n
Les messages serveur sont en anglais neutre ; le libellé affiché FR/EN est géré
côté frontend selon `lang` (choisi sur l'écran de connexion et propagé à tout le
parcours). Le BFF peut aussi mapper les codes de statut en messages FR/EN.

## Sécurité côté BFF
Le JWT (+ refresh + mfa_token) **ne sort jamais** du backend : le frontend ne
reçoit qu'un identifiant de session opaque (`session`) ou de challenge (`pending`).
