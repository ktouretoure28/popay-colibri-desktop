export const fr = {
  // Language switch
  langFr: "FR",
  langEn: "EN",

  // Left brand panel
  heroTitle: "La paie, enfin simple.",
  heroSub: "Souscription, onboarding guidé, première paie — sans spécialiste RH. Popay Colibri met votre paie en route en quelques jours.",
  statUsers: "utilisateurs actifs",
  statCountries: "pays couverts",
  statYears: "ans d'expérience RH",

  // Rotating banner slides
  ads: [
    { icon: "🚀", title: "Première paie en une journée", text: "Souscription, onboarding guidé, 23 bulletins — sans spécialiste RH." },
    { icon: "⚡", title: "Paiements instantanés PI-SPI", text: "Salaires versés en quelques secondes, 24/7, dans toute l'UEMOA." },
    { icon: "📱", title: "Self-Service Employé & Manager", text: "Bulletins expliqués, congés et validations — sur mobile aussi." },
    { icon: "🌍", title: "Multi-législations africaines", text: "Sénégal, Maroc, Maurice, Côte d'Ivoire — règles légales incluses." },
  ],

  // Login form
  loginTitle: "Bon retour",
  loginSub: "Connectez-vous pour gérer votre paie Colibri.",
  loginId: "Identifiant",
  loginIdPh: "prenom.nom@entreprise.com",
  loginPw: "Mot de passe",
  otp2fa: "Code de vérification (2FA) si activé",
  force2fa: "Forcer la 2FA à cette connexion (DEV)",
  forgot: "Mot de passe oublié ?",
  loginBtn: "Se connecter",
  loggingIn: "Connexion…",
  orSso: "ou continuer avec",
  ssoSoon: "SSO bientôt disponible",

  // Essayer Colibri card
  noAccount: "Pas encore de compte ?",
  noAccountSub: "Créez votre espace en 5 minutes.",
  tryBtn: "Essayer Colibri",

  // OTP screen
  otpTitle: "Vérification en deux étapes",
  otpSub: "Saisissez le code à 6 chiffres qui vous a été envoyé.",
  otpBtn: "Vérifier",
  otpBack: "Retour",
  otpResent: "Un nouveau code a été envoyé.",

  // Password reset
  resetTitle: "Réinitialiser le mot de passe",
  resetSub: "Saisissez votre e-mail : nous vous enverrons un code de vérification.",
  resetEmail: "E-mail",
  resetSend: "Envoyer le code",
  resetCode: "Code de vérification",
  resetNewPw: "Nouveau mot de passe",
  resetConfirm: "Confirmer le mot de passe",
  resetApply: "Changer le mot de passe",
  resetDone: "Mot de passe modifié. Vous pouvez vous connecter.",
  resetBack: "Retour à la connexion",

  // Landing
  welcome: "Bienvenue",
  landingSub: "Votre espace Popay Colibri.",
  goClientZone: "Espace Client",
  goClientZoneSub: "Gérez votre compte, vos factures, votre contrat et vos administrateurs.",
  goTasks: "Tâches guidées",
  goTasksSub: "Préparez votre première paie, étape par étape.",
  goPayroll: "Application de paie",
  goPayrollSub: "Le back-office paie (à venir dans ce lot).",
  logout: "Se déconnecter",

  // Errors / toasts
  err400: "E-mail et mot de passe requis.",
  err401: "E-mail ou mot de passe incorrect.",
  err403: "Accès à Colibri non autorisé pour ce compte.",
  err423: "Compte verrouillé après 5 tentatives. Réessayez dans 15 minutes.",
  err5xx: "Service indisponible. Réessayez plus tard.",
  errNet: "Connexion au serveur impossible.",
  soon: "Bientôt disponible.",

  // Onboarding
  onb: {
    backToLogin: "Retour à la connexion",
    alreadyAccount: "J'ai déjà un compte",
    welcomeEyebrow: "Bienvenue dans Popay Paie",
    welcomeTitle: "Mettons votre paie en route.",
    welcomeLead: "Souscription, création de votre instance et configuration guidée — sans spécialiste RH.",
    start: "C'est parti",
    steps: [
      { t: "Administration", s: "Environ 10 minutes" },
      { t: "Nous créons votre instance", s: "Prête en quelques instants" },
      { t: "Configuration guidée dans l'app", s: "À votre rythme" },
    ],
    saveExit: "Enregistrer & reprendre plus tard",
    wizardTitle: "Créez votre instance Popay",
    stepOf: "Étape {n} sur 6",
    yourInstall: "Votre installation",
    autosave: "Tout ce que vous saisissez est enregistré automatiquement.",
    prefill: "Remplir avec des données d'exemple",
    back: "Retour",
    next: "Continuer",
    create: "Créer mon instance",
    // step labels
    s1: "Informations société", s1h: "Infos légales & contact",
    s2: "Vos informations", s2h: "Compte administrateur",
    s3: "Authentification", s3h: "Comment votre équipe se connecte",
    s4: "Mode d'accès", s4h: "Qui accède au lancement",
    s5: "Offre & facturation", s5h: "Choisissez votre offre",
    s6: "Contrat", s6h: "Relire & accepter",
    // step 1 fields
    companyName: "Raison sociale", spaceId: "Identifiant d'espace",
    country: "Pays", regNo: "N° d'immatriculation", address: "Adresse du siège",
    sector: "Secteur d'activité", headcount: "Nombre d'employés",
    spaceAvail: "Disponible", spaceTaken: "Déjà utilisé",
    // step 2
    firstName: "Prénom", lastName: "Nom", emailPro: "Email professionnel",
    phone: "Téléphone", jobTitle: "Fonction",
    // step 3
    authSso: "Authentification unique (SSO)", authPwd: "Email & mot de passe",
    authPwdDesc: "Un lien d'activation + double authentification (2FA).",
    password: "Mot de passe",
    // step 4
    accessSelf: "Moi seul pour l'instant", accessPortal: "Ouvrir le portail employé",
    // step 5
    monthly: "Mensuel", yearly: "Annuel · 2 mois offerts",
    recommended: "Recommandé", seats: "Licences employés", total: "Total estimé",
    perMonth: "/ mois", perYear: "/ an",
    // step 6
    contractLead: "Téléchargez et relisez vos documents, puis acceptez pour créer votre instance.",
    docService: "Contrat de service", docDpa: "Accord de traitement des données (RGPD)",
    docMandate: "Mandat de paie", download: "Télécharger", downloaded: "Téléchargé",
    accept: "J'accepte les conditions ci-dessus au nom de {company}.",
    // creating / ready
    creating: "Création de votre instance Popay…",
    creatingSub: "Mise en place de votre espace, des rôles et du moteur de paie.",
    readyEyebrow: "Installation terminée",
    readyTitle: "Félicitations — {company} est prêt.",
    spaceAddr: "L'adresse de votre espace",
    copy: "Copier", copied: "Copié !",
    openApp: "Ouvrir mon espace",
    // app / guided tasks
    tasksTitle: "Préparez votre première paie",
    tasksDone: "{d} tâche(s) prête(s) sur {n}",
    statusTodo: "À faire", statusProgress: "En cours", statusReady: "Prêt",
    taskStart: "Lancer l'assistant", taskContinue: "Continuer", taskReview: "Revoir",
    taskScreenOf: "Étape {n} sur 3", markReady: "Marquer comme prêt",
    readyToRun: "Prêt à lancer la paie ?", runPayroll: "Lancer la première paie",
    needHelp: "Besoin d'aide ?", bookCall: "Réserver un appel de 20 min",
    openDashboard: "Ouvrir mon tableau de bord",
    taskNames: {
      PAY_ELEMENTS: "Éléments de paie", EMPLOYEES: "Employés",
      PAY_CALENDAR: "Calendrier de paie", PAY_DETAILS: "Coordonnées de paiement",
      TAX_SOCIAL: "Fiscalité & sécurité sociale", APPROVAL: "Circuit de validation",
    } as Record<string, string>,
  },

  // Client Zone
  cz: {
    backToPayroll: "Retour à l'app de paie",
    groupAccount: "Compte & facturation", groupManage: "Gestion & support",
    nav: {
      overview: "Vue d'ensemble", company: "Informations société",
      invoices: "Factures & paiements", contract: "Contrat", plan: "Offre & palier",
      options: "Options & add-ons", admins: "Administrateurs", tickets: "Support",
      contacts: "Contacts clés", settings: "Paramètres", data: "Données & confidentialité",
    } as Record<string, string>,
    // Page titles shown in the topbar (proto `titles` map — differ from nav labels)
    titles: {
      overview: "Vue d'ensemble", company: "Informations société",
      invoices: "Factures & paiements", contract: "Contrat & renouvellement",
      plan: "Offre & palier", options: "Options & add-ons",
      admins: "Administrateurs & accès", tickets: "Support",
      contacts: "Contacts clés", settings: "Paramètres & personnalisation",
      data: "Données & confidentialité",
    } as Record<string, string>,
    welcomeBack: "Bon retour",
    tiles: {
      account: "Statut du compte", nextInvoice: "Prochaine facture", plan: "Offre",
      licences: "Licences", modules: "Modules actifs", tickets: "Tickets ouverts",
    },
    active: "Actif", none: "—",
    recentTickets: "Tickets récents", seeAll: "Tout voir",
    edit: "Modifier", save: "Enregistrer", cancel: "Annuler",
    companyProfile: "Profil de la société",
    fields: { legislation: "Pays / législation", sector: "Secteur", headcount: "Effectif", address: "Adresse", regNo: "N° d'immatriculation", phone: "Téléphone", email: "E-mail" },
    invoiceNo: "Facture", period: "Période", due: "Échéance", amount: "Montant", status: "Statut", pdf: "PDF",
    changePlan: "Changer d'offre", currentPlan: "Offre actuelle", licencesLabel: "Licences",
    billingCycle: "Cycle de facturation",
    optionOn: "Activé", optionOff: "Désactivé", enable: "Activer", disable: "Désactiver",
    contractAccepted: "Contrat accepté", startDate: "Date de début", renewalDate: "Renouvellement",
    documents: "Documents contractuels",
    invite: "Inviter un administrateur", inviteEmail: "E-mail", roles: "Rôles",
    revoke: "Révoquer", editRoles: "Modifier les rôles", sendInvite: "Envoyer l'invitation",
    newTicket: "Nouveau ticket", subject: "Sujet", category: "Catégorie", priority: "Priorité",
    message: "Message", send: "Envoyer", ticketCreated: "Ticket créé.",
    dataExport: "Exporter mes données (RGPD)", requestExport: "Demander l'export",
    dataDelete: "Supprimer le compte", requestDelete: "Demander la suppression",
    deleteWarn: "Cette action est irréversible. Toutes vos données seront supprimées.",
    deleteConfirmType: "Tapez le nom de votre espace pour confirmer :",
    deleteReason: "Motif (optionnel)", confirmDelete: "Envoyer la demande",
    roleAppadmin: "Admin application", roleFinance: "Facturation", roleSupport: "Support", roleData: "Données",
    noAccess: "Votre rôle ne donne pas accès à cette section.",
    chooseTitle: "Choisissez une société",
    chooseSubtitle: "Vous avez accès à plusieurs sociétés. Sélectionnez celle sur laquelle travailler — elle deviendra votre société par défaut.",
    switchCompany: "Changer de société",
    companySwitched: "Société changée",
    unsaved: "Modifications non enregistrées",
    saving: "Enregistrement…",
    saveChanges: "Enregistrer les modifications",
    display: "Affichage",
    saved: "Enregistré.", updated: "Mis à jour.",
    keyContacts: "Vos contacts clés",
    settingsTitle: "Paramètres & personnalisation",
  },
};

export type Dict = typeof fr;
