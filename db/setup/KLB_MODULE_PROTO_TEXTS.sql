--------------------------------------------------------------------------------
-- Script : KLB_MODULE_PROTO_TEXTS.sql
-- Theme  : Align the modules catalogue on the EXACT prototype texts (names,
--          descriptions, icons, "Inclut par défaut" features). Idempotent
--          (plain updates via TAPI). Run with @ (file) so UTF-8 accents are
--          stored correctly — do NOT paste through stdin.
--------------------------------------------------------------------------------
set define off
set serveroutput on
declare
  procedure upd(p_code varchar2, p_name varchar2, p_desc varchar2, p_icon varchar2, p_feats varchar2) is
    l_pk number; l_row klb_module_t%rowtype;
  begin
    select module_id into l_pk from klb_module_t where module_code = p_code;
    l_row := klb_module_tapi.read_row(p_module_id => l_pk);
    l_row.name := p_name; l_row.description := p_desc; l_row.icon := p_icon; l_row.features := p_feats;
    klb_module_tapi.update_row(p_row => l_row);
  exception when no_data_found then dbms_output.put_line('[mod] skip ' || p_code);
  end;
begin
  upd('PAYROLL', 'Paie', 'Exécutez une paie conforme et générez les bulletins.', 'fa-money-check-dollar',
      'Paies guidées|Génération des bulletins|Export SEPA & fichier bancaire');
  upd('DOCS', 'Documents', 'Stockez bulletins et documents RH en sécurité.', 'fa-folder',
      'Coffre à bulletins|Stockage des contrats');
  upd('TIME', 'Temps & présences', 'Suivez heures, feuilles de temps et heures supplémentaires.', 'fa-business-time',
      'Pointage entrée / sortie|Feuilles de temps|Suivi des heures supp.');
  upd('LEAVE', 'Congés & absences', 'Gérez demandes de congés, soldes et calendriers.', 'fa-umbrella-beach',
      'Demandes & validations|Suivi des soldes|Calendrier d''équipe');
  upd('RECRUIT', 'Recruit', 'Publiez des offres et suivez les candidats.', 'fa-user-plus',
      'Offres d''emploi|Suivi des candidatures');
  upd('PERFORM', 'Perform', 'Entretiens, objectifs et 1:1.', 'fa-arrow-trend-up',
      'Entretiens & objectifs|Modèles de 1:1');
  upd('REPORTS', 'Reporting & analytics', 'Rapports standards et tableaux de bord personnalisés.', 'fa-chart-column',
      'Rapports standards|Exports de données');
  upd('PRIORITY_SUPPORT', 'Support prioritaire', 'Réponses plus rapides et ligne directe avec un spécialiste paie.', 'fa-headset', null);
  upd('API_ACCESS', 'API & intégrations', 'Connectez Popay à vos outils SIRH, comptabilité et BI.', 'fa-plug', null);
  upd('EXTRA_STORAGE', 'Stockage étendu', 'Espace documentaire supplémentaire.', 'fa-database', null);
  commit;
  dbms_output.put_line('[mod] prototype texts applied.');
end;
/
