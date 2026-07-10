--------------------------------------------------------------------------------
-- Script : KLB_MODULE_SEED.sql
-- Theme  : Seed the modules & account-options catalogue (Colibri Desktop)
-- Role   : Inserts the catalogue rows (from the design prototype) if missing.
--          Default prices only — per-legislation prices/exclusions are managed
--          in KLB_MODULE_LEG_T. Idempotent; DML via the TAPIs.
--------------------------------------------------------------------------------
set serveroutput on
declare
  procedure ins(p_code varchar2, p_type varchar2, p_name varchar2, p_desc varchar2,
                p_icon varchar2, p_core varchar2, p_price number, p_ord number) is
    l_row klb_module_t%rowtype;
    l_id  number;
    l_cnt pls_integer;
  begin
    select count(*) into l_cnt from klb_module_t where module_code = p_code;
    if l_cnt = 0 then
      l_row.module_code   := p_code;
      l_row.module_type   := p_type;
      l_row.name          := p_name;
      l_row.description   := p_desc;
      l_row.icon          := p_icon;
      l_row.core_flag     := p_core;
      l_row.price         := p_price;
      l_row.display_order := p_ord;
      l_row.active_flag   := 'Y';
      l_id := klb_module_tapi.create_row(p_row => l_row);
      dbms_output.put_line('[klb-modules] created ' || p_code);
    end if;
  end ins;
begin
  -- Modules (region "Modules")
  ins('PAYROLL', 'MODULE', 'Paie',                'Moteur de paie multi-législations — le cœur de Colibri.', 'fa-money-check-dollar', 'Y', null, 1);
  ins('DOCS',    'MODULE', 'Documents',           'Bulletins et documents RH distribués en ligne.',          'fa-folder-open',        'Y', null, 2);
  ins('TIME',    'MODULE', 'Temps & présences',   'Pointages, plannings et heures supplémentaires.',         'fa-clock',              'N', 8,    3);
  ins('LEAVE',   'MODULE', 'Congés & absences',   'Demandes, soldes et validations de congés.',              'fa-umbrella-beach',     'N', 5,    4);
  ins('RECRUIT', 'MODULE', 'Recrutement',         'Offres, candidats et embauches.',                          'fa-user-plus',          'N', 12,   5);
  ins('PERFORM', 'MODULE', 'Performance',         'Objectifs, entretiens et évaluations.',                    'fa-chart-line',         'N', 10,   6);
  ins('REPORTS', 'MODULE', 'Rapports & analyses', 'Tableaux de bord et exports avancés.',                     'fa-chart-pie',          'N', 9,    7);
  -- Options du compte (region "Options du compte")
  ins('PRIORITY_SUPPORT', 'OPTION', 'Support prioritaire', 'Réponse en priorité, canal dédié.',        'fa-headset',  'N', 29, 10);
  ins('API_ACCESS',       'OPTION', 'API & intégrations',  'Accès API et connecteurs tiers.',          'fa-plug',     'N', 19, 11);
  ins('EXTRA_STORAGE',    'OPTION', 'Stockage étendu',     'Espace documentaire supplémentaire.',      'fa-database', 'N', 9,  12);
  commit;
  dbms_output.put_line('[klb-modules] seed done.');
end;
/
