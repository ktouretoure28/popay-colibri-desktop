# Déploiement — Colibri Desktop (`klb_`) sur la base DEV

## Principe
Tout l'accès base passe par les **API REST ORDS** (`/klb_colibri/…`). Le
déploiement DB installe uniquement des objets **neufs préfixés `klb_`** ; il ne
modifie **aucun** objet existant. Le script est ré-exécutable (packages en
`create or replace`, setup idempotent).

## Pré-requis
- **VPN Popay actif** (la base `devdb01.otavcn.oraclevcn.com:1521` n'est
  joignable que par le VPN). ⚠️ ORDS, lui, est **public** (`goto.dev.popay.hr`),
  donc le *smoke test REST* ne nécessite pas le VPN une fois la base déployée.
- **SQLcl** (recommandé) ou SQL\*Plus, capable d'interpréter les `@@` et les
  blocs PL/SQL. Le runner JDBC mono-instruction du projet mobile (`tools/dbq.sh`)
  ne suffit **pas** pour `install.sql`.
  Installation rapide de SQLcl : `brew install --cask sqlcl` (ou téléchargement
  Oracle). Vérifier : `sql -v`.
- **Identifiants** : compte proxy `ktoure[brutus_prod]` sur la base DEV. Ils sont
  déjà dans `claude_code/db/.env.local` (non versionné) — ne jamais les recopier
  en clair ni les committer.

## Étapes
```bash
# 1) VPN actif, puis, depuis le dossier db/ du projet Desktop :
cd "CLB_Colibri/DeskTop/db"

# 2) Charger les identifiants DEV (mêmes que le projet mobile)
set -a; source "../../../claude_code/db/.env.local"; set +a

# 3) Lancer l'installation via SQLcl (EZConnect)
sql "ktoure[BRUTUS_PROD]/${DB_PASS}@${DB_HOST}:${DB_PORT}/${DB_SERVICE}" @install.sql
```
En fin de script, la requête de vérification liste les objets `KLB%` : ils
doivent tous être **`VALID`**.

## Vérification REST (sans VPN, ORDS public)
```bash
cd "CLB_Colibri/DeskTop/db/deploy"
./smoke_test.sh                          # endpoints pré-auth + gardes 401/404
./smoke_test.sh mon.email@popay.com 'MonMotDePasse'   # + login réel + /execute
```
Attendu : `onboarding/*` → 200 ; `execute` sans token → 401 ; token bidon → 401 ;
login réel → 200 (JWT) ; `PING` → 200 ; procédure inconnue → 404.

## Rollback
Objets tous préfixés `klb_` : pour retirer le projet, `drop` des packages,
tables `klb_*_t` et du module ORDS `KLB_COLIBRI_DESKTOP`. La responsabilité
`Colibri` et l'utilisateur `khadim_dev` sont **partagés** avec le projet mobile —
ne pas les supprimer.
