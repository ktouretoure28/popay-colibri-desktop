# Handoff : Popay Colibri — Connexion, Souscription (« Essayer Colibri ») & Espace Client

## Overview
Ce package couvre trois parcours du SaaS de paie **Popay Colibri** (Popay — popay.com, « Boost HR ») destinés aux entreprises de 50 à 200 employés en Afrique multi-législations (Sénégal, Maroc, Maurice, Côte d'Ivoire) :

1. **Page de connexion** — identifiant/mot de passe, SSO, 2FA, switch FR/EN.
2. **Flux « Essayer Colibri »** — parcours complet de souscription : page marketing d'accueil → wizard « Créez votre instance Popay » (6 étapes) → création d'instance → page « Installation terminée » → liste de tâches guidées pour la première paie.
3. **Espace Client** — portail de gestion du compte client (Overview, société, factures & paiements, contrat, offre, options, administrateurs, tickets, données).

## About the Design Files
Les fichiers de ce bundle sont des **références de design créées en HTML** (Design Components interactifs) — des prototypes montrant l'apparence et le comportement attendus, **pas du code de production à copier tel quel**. La tâche est de **recréer ces designs dans l'environnement du codebase cible** (React, Vue, etc.) avec ses patterns et bibliothèques existants — ou, si aucun environnement n'existe encore, de choisir le framework le plus adapté (recommandation : React + TypeScript) et d'y implémenter les designs.

## Fidelity
**Haute fidélité (hifi)** : couleurs, typographies, espacements, copies et interactions sont finaux. Recréer l'UI au pixel près avec les conventions du codebase.

## Fichiers de référence
| Fichier | Contenu |
|---|---|
| `Popay Colibri.dc.html` | App principale. **Page de connexion = premier écran** (state `screen:'login'`). Contient aussi tout le back-office paie (hors périmètre de ce handoff, sauf la connexion et la navigation sortante). |
| `Popay Colibri Onboarding.dc.html` | Flux « Essayer Colibri » complet en **français** : welcome, wizard admin 6 étapes, creating, ready, app à tâches guidées. |
| `Popay Colibri Onboarding EN.dc.html` | Même flux en **anglais** (les deux fichiers sont identiques structurellement ; en prod : un seul code + i18n). |
| `Popay Colibri Client Zone.dc.html` | Espace Client (Overview par défaut), rôles simulables, modales (upgrade plan, contact, invitation, tickets, suppression de données). |
| `assets/` | Logos Popay officiels (couleur + blanc), vagues de marque. **Ne jamais recréer le logo.** |
| `_ds/popay-design-system-.../colors_and_type.css` | Tokens CSS officiels de la marque. |

## Navigation inter-parcours (implémentée dans les prototypes)
- Connexion : bouton **« Essayer Colibri »** → page welcome onboarding (FR ou EN **selon la langue choisie sur la page de connexion** — state `lang`).
- Welcome : « C'est parti » → wizard ; « J'ai déjà un compte » / « Retour à la connexion » → page de connexion ; switch EN/FR en haut à droite.
- Wizard : « Enregistrer & reprendre plus tard », « Retour à la connexion ».
- Fin du flux : « Ouvrir mon espace » → app à tâches ; « Ouvrir mon tableau de bord » → app principale.
- App principale, bas de sidebar : **« Espace Client »** → Client Zone (section Overview) ; Client Zone « Back to payroll app » → app principale.
- Un refresh revient toujours à la page de connexion (la connexion est la racine).

## Écrans

### 1. Connexion (`Popay Colibri.dc.html`, state `screen:'login'`)
- **Layout** : 2 colonnes. Gauche = panneau bleu Popay `#009DC5` (logo blanc, tagline, **bandeau publicitaire rotatif** ~320px de haut : icône sur pastille blanche 84px, titre Poppins 26px blanc, texte 16.5px, points de navigation cliquables, rotation auto 4,5s). Droite = formulaire sur blanc.
- **Formulaire** : identifiant, mot de passe, bouton « Se connecter » (bleu #0095b3, radius 7px), boutons SSO (Google, Apple, Facebook, Microsoft), étape OTP 2FA (6 chiffres) après login si activé.
- **Switch langue FR/EN** en haut à droite — détermine la langue de tout le parcours.
- **Carte « Essayer Colibri »** sous le formulaire : titre + sous-texte + bouton → onboarding.
- Démo : tout identifiant/mot de passe accepté.

### 2. Flux « Essayer Colibri » (`Popay Colibri Onboarding[ EN].dc.html`)
**Phase welcome** (fond bleu marque, vague Popay, logo blanc) :
- Hero « Mettons votre paie en route » + 3 étapes (Administration ~10 min / Nous créons votre instance / Configuration guidée), CTA « C'est parti », lien « J'ai déjà un compte », stats Popay (>70.000 utilisateurs actifs, >170 clients, >20 ans RH).
- Sections : « Comment se déroule votre installation » (2 parties), « Ce que vous configurerez dans l'app » (6 cartes de données à rassembler), CTA final.
**Phase wizard** (« Créez votre instance Popay ») — rail vertical gauche à 6 étapes, sauvegarde auto :
1. Informations société (raison sociale, identifiant/URL d'espace, pays LOV : Sénégal/Maroc/Maurice/Côte d'Ivoire/Belgique/France, n° immatriculation, adresse, secteur, effectif) + « Remplir avec des données d'exemple ».
2. Compte administrateur (prénom, nom, email pro, téléphone, fonction).
3. Authentification : SSO (Microsoft Entra, Google Workspace, SAML) OU email + mot de passe avec 2FA.
4. Mode d'accès : « Moi seul » ou « Ouvrir le portail employé ».
5. Offre & facturation : Starter / Scale-up (Recommandé), mensuel/annuel (2 mois offerts), licences ±, total estimé.
6. Contrat : téléchargement des 3 documents (Contrat de service, Accord de traitement des données RGPD, Mandat de paie) puis case d'acceptation → « Créer mon instance ».
**Phase creating** : spinner « Création de votre instance Popay… ».
**Phase ready** : félicitations, adresse de l'espace (copiable), instructions selon méthode d'auth, « Ouvrir mon espace ».
**Phase app** : liste des 6 tâches guidées (Éléments de paie, Employés, Calendrier de paie, Coordonnées de paiement, Fiscalité & sécurité sociale, Circuit de validation), chacune avec mini-wizard 3 écrans, statuts À faire/En cours/Prêt, encart « Prêt à lancer la paie ? » + « Besoin d'aide ? » (appel 20 min).

### 3. Espace Client (`Popay Colibri Client Zone.dc.html`)
- **Layout** : sidebar gauche (logo, « Back to payroll app », nav en 2 groupes Account/Manage) + contenu.
- **Overview** (défaut) : 6 tuiles de stats (statut compte, prochaine facture, contrat, licences, modules, tickets), actions rapides, aperçu des tickets.
- **Sections** : Company details, Invoices & payments, Contract & renewal, Plan & tier, Options & add-ons, Administrators & access, Support tickets, Data & privacy (export RGPD, suppression avec double confirmation).
- **Rôles** (chips en haut, simulables) : App admin, Billing, Support, Data — chaque section n'est visible que pour les rôles autorisés (`SECROLES`).
- **Modales** : édition société, changement de plan, invitation admin, édition rôles, ticket, contact, confirmations.
- (Chrome actuellement en anglais — prévoir i18n FR/EN comme le reste.)

## Design Tokens (extraits de `colors_and_type.css` — s'y référer)
- **Popay Blue** `#009DC5` (dominant), **Deep Blue** `#0070C0`, **Purple** `#7D326D`, **Near Black** `#1D171A`.
- Accents : Coral `#E57146`, Pink `#D13F59`, Lime `#93C544`, Amber `#EFA742`, Light Teal `#AAD9E1`, Light Gray `#F2F2F2`.
- **Poppins Bold** pour titres/boutons, **Calibri** pour le corps. Pas de gradients. Radius 4–8px (999px pour chips). Ombres minimales `0 1px 3px rgba(0,0,0,0.06)`. Transitions 180–240ms.

## State management (cible)
- `lang: 'fr'|'en'` global, persisté, initialisé sur la page de connexion.
- Onboarding : progression du wizard persistée côté serveur (« Enregistrer & reprendre plus tard » réel), instance créée en fin d'étape 6.
- Client Zone : rôles issus du backend (pas simulés), factures/contrat/tickets via API.
- Auth réelle : sessions, SSO OIDC/SAML, OTP.

## Interactions clés à reproduire
- Recalcul/validation à la volée dans le wizard (URL d'espace générée depuis l'identifiant société).
- Boutons désactivés tant que les champs requis / l'acceptation contrat ne sont pas remplis.
- Toasts de confirmation ; états busy/succès sur les actions.
- Bandeau publicitaire du login : rotation auto + navigation par points, pause implicite au clic.

## Assets
`assets/popay-logo-color.png`, `assets/popay-logo-white.png`, `assets/popay-wave-blue.jpeg`, `assets/popay-wave-white.jpeg` — fichiers officiels, à utiliser tels quels.
