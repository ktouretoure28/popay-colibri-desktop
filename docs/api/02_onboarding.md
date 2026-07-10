# Onboarding « Essayer Colibri » — Colibri Desktop

Parcours : welcome → wizard 6 étapes → creating → ready → app à tâches guidées.
Endpoints pré-auth (token-less), sauf les tâches guidées (via `/execute`).

## Brouillon (Enregistrer & reprendre plus tard)
- `POST onboarding/save-draft` `{ draft_token?, email, lang, current_step, payload }`
  → `{ status, draft_token, current_step }`. Sans `draft_token` : nouveau
  brouillon (token généré). `payload` = état complet du wizard en JSON, stocké
  dans `klb_onboarding_draft_t` (mot de passe exclu).
- `POST onboarding/get-draft` `{ draft_token }` → `{ status, lang, current_step, payload }`.

## Listes de référence (LOV)
- `POST onboarding/legislations` `{ lang }` → pays/législations (lookup
  `LEGISLATION` — Sénégal, Maroc, Maurice, Côte d'Ivoire, Belgique, France…).
- `POST onboarding/grids` `{ legislation }` → grilles salariales (`pay_tables`
  type `GC`), alimente `scal_tab_id`.
- `POST onboarding/plans` `{ lang }` → Starter / Scale-up (recommandé), prix/mois,
  `yearly_free_months:2`.
- `POST onboarding/space-check` `{ identifier }` → `{ identifier(slug), available }`.

## Création d'instance (tout-ou-rien)
`POST onboarding/create-instance` — payload à plat des 6 étapes :
```json
{ "first_name","last_name","email","password","phone","job_title",
  "company_name","company_desc","registration_no","address","sector","headcount",
  "legislation","scal_tab_id","auth_method","access_mode",
  "plan_code","billing_cycle","licences","contract_accepted":"Y",
  "space_identifier","draft_token" }
```
`klb_onboarding_pkg.create_instance` (adapté du subscription mobile) :
compagnie (`per_companies_api`) + lien app Colibri + paie (résolue, grille
appliquée) + user APEX + mot de passe Popay (si `auth_method=PASSWORD`) + lien
paie + responsabilité Colibri, enregistrement `klb_instance_t`, **seed des 6
tâches guidées + des 4 rôles** (créateur = App admin/Billing/Support/Data),
brouillon marqué `SUBMITTED`.

Réponses : **201** `{ instance_id, space_identifier, space_url, auth_method, ... }`
· **400** champ manquant / contrat non accepté / mot de passe requis ·
**409** e-mail ou espace déjà utilisé, nom société déjà pris · **500**.

> Provisioning asynchrone : le prototype affiche un spinner « creating » ; la
> création est synchrone ici (rapide) mais l'UI peut poller un futur
> `onboarding/status` si besoin.

## Tâches guidées (authentifié, via /execute)
6 tâches, chacune un mini-wizard 3 écrans, statut TODO/IN_PROGRESS/READY :
`PAY_ELEMENTS, EMPLOYEES, PAY_CALENDAR, PAY_DETAILS, TAX_SOCIAL, APPROVAL`.
- `ONB_TASK_LIST` → `{ tasks:[{task_code,status,current_screen}] }`
- `ONB_TASK_GET` `{ task_code }` → détail + payload sauvegardé
- `ONB_TASK_SAVE` `{ task_code, current_screen, status?, payload }` — avance le
  statut (READY au 3ᵉ écran). La logique métier enveloppera les procédures paie
  éprouvées (éléments, employés, cycle) — câblage progressif.
