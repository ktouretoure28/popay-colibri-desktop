# Espace Client — Colibri Desktop

Tout passe par le dispatcher authentifié `POST /klb_colibri/execute`
`{ procedure, params }`. L'instance du client est résolue depuis la compagnie
connectée (`klb_session_pkg.g_ctx_comp_id` → `klb_instance_t`). Chaque section
est **gatée par rôle côté serveur** (`klb_clientzone_pkg.authorize`) ; refus → **403**.

## Session & rôles
- `CZ_SESSION` → `{ instance_id, email, company, roles:[...] }` (pilote la
  visibilité des sections). Toujours visible.

## Overview (`*`)
- `CZ_OVERVIEW` → `tiles:{ account_status, next_invoice:{amount,due_date}, plan,
  licences, active_modules, open_tickets }` + `recent_tickets:[...]`.

## Société (appadmin, billing)
- `CZ_COMPANY_GET` → profil (jointure `klb_instance_t` + `per_companies`).
- `CZ_COMPANY_SAVE` `{ sector, headcount, address, registration_no, phone }`.

## Offre & tier (billing)
- `CZ_PLAN_GET` → `{ plan_code, billing_cycle, licences }`.
- `CZ_PLAN_CHANGE` `{ plan_code?, billing_cycle?, licences? }`.

## Options (appadmin)
- `CZ_OPTION_LIST` → `{ options:[{option_code, enabled}] }`.
- `CZ_OPTION_TOGGLE` `{ option_code, enabled:true|false }` (upsert).

## Factures (billing)
- `CZ_INVOICE_LIST` → `{ invoices:[...] }` · `CZ_INVOICE_GET` `{ invoice_id }`.
- `CZ_INVOICE_PDF` → **501** (à câbler au store de documents / CDN).

## Contrat (billing)
- `CZ_CONTRACT_GET` → `{ accepted, plan_code, billing_cycle, start_date,
  renewal_date, documents:[SERVICE_CONTRACT, GDPR_DPA, PAYROLL_MANDATE] }`.

## Administrateurs (appadmin)
- `CZ_ADMIN_LIST` → `{ admins:[{email, roles:[...]}] }`.
- `CZ_ADMIN_INVITE` `{ email, roles:[...] }` (défaut `support`).
- `CZ_ADMIN_ROLES` `{ email, roles:[...] }` (remplace le jeu de rôles actif).
- `CZ_ADMIN_REVOKE` `{ email }` (interdit sur soi-même).
  > Rôles stockés dans `klb_admin_role_t`. L'attribution de la responsabilité
  > Popay réelle à un nouvel invité (création user APEX + resp Colibri) est un
  > hook de suivi.

## Tickets (support)
- `CZ_TICKET_LIST` → `{ tickets:[...] }` · `CZ_TICKET_GET` `{ ticket_id }`.
- `CZ_TICKET_CREATE` `{ subject, body, category, priority? }` → 201.

## Données & RGPD (data)
- `CZ_DATA_EXPORT` → 201 `{ data_request_id }` (demande d'export).
- `CZ_DATA_DELETE` `{ confirm:true, reason? }` → 201 ; sans `confirm` → **400**
  (double confirmation exigée). Requêtes tracées dans `klb_data_request_t`,
  traitées en asynchrone.
