--------------------------------------------------------------------------------
-- Script : KLB_API_REGISTRY_SEED.sql
-- Theme  : Seed the dispatcher registry (Colibri Desktop)
-- Role   : Declares every dispatcher procedure: which dispatcher serves it and,
--          for SECURED ones, which responsibilities are allowed (CSV; null = any
--          authenticated [COLIBRI] user). Idempotent (upsert via the TAPI).
--          Run AFTER the registry table + its TAPI exist.
--------------------------------------------------------------------------------
set serveroutput on
declare
  procedure reg(p_name varchar2, p_disp varchar2, p_allowed varchar2, p_desc varchar2) is
    l_row klb_api_registry_t%rowtype;
  begin
    l_row.procedure_name := upper(p_name);
    l_row.dispatcher     := p_disp;
    l_row.allowed_resps  := p_allowed;
    l_row.description    := p_desc;
    l_row.active_flag    := 'Y';
    klb_api_registry_tapi.create_or_update_row(p_row => l_row);
  end reg;
begin
  ---- PUBLIC (no control, no session) ----
  reg('ONB_LEGISLATIONS',   'PUBLIC', null, 'Onboarding - legislation LOV');
  reg('ONB_GRIDS',          'PUBLIC', null, 'Onboarding - salary grids LOV');
  reg('ONB_PLANS',          'PUBLIC', null, 'Onboarding - plans catalogue');
  reg('ONB_SPACE_CHECK',    'PUBLIC', null, 'Onboarding - space identifier availability');
  reg('ONB_SAVE_DRAFT',     'PUBLIC', null, 'Onboarding - save wizard draft');
  reg('ONB_GET_DRAFT',      'PUBLIC', null, 'Onboarding - resume wizard draft');
  reg('ONB_CREATE_INSTANCE','PUBLIC', null, 'Onboarding - provision instance (self admin session)');
  reg('PWD_RESET_REQUEST',  'PUBLIC', null, 'Password reset - request code');
  reg('PWD_RESET_VERIFY',   'PUBLIC', null, 'Password reset - verify code + change password');

  ---- SECURED (JWT + responsibility + session) ----
  reg('PING',            'SECURED', null, 'Connectivity check (any [COLIBRI] user)');
  reg('ONB_TASK_LIST',   'SECURED', null, 'Guided tasks - list');
  reg('ONB_TASK_GET',    'SECURED', null, 'Guided tasks - get');
  reg('ONB_TASK_SAVE',   'SECURED', null, 'Guided tasks - save');
  reg('CZ_MY_COMPANIES',       'SECURED', null, 'Multi-company - companies of the connected user');
  reg('CZ_SET_DEFAULT_COMPANY','SECURED', null, 'Multi-company - set default company preference');
  reg('CZ_SESSION',      'SECURED', null, 'Client Zone - session + roles');
  reg('CZ_OVERVIEW',     'SECURED', null, 'Client Zone - overview');

  reg('CZ_COMPANY_GET',  'SECURED', '[COLIBRI][APPADMIN],[COLIBRI][FINANCE]', 'Client Zone - company (read)');
  reg('CZ_COMPANY_SAVE', 'SECURED', '[COLIBRI][APPADMIN],[COLIBRI][FINANCE]', 'Client Zone - company (save)');

  reg('CZ_PLAN_GET',     'SECURED', '[COLIBRI][FINANCE]', 'Client Zone - plan (read)');
  reg('CZ_PLAN_CHANGE',  'SECURED', '[COLIBRI][FINANCE]', 'Client Zone - plan (change)');
  reg('CZ_INVOICE_LIST', 'SECURED', '[COLIBRI][FINANCE]', 'Client Zone - invoices (list)');
  reg('CZ_INVOICE_GET',  'SECURED', '[COLIBRI][FINANCE]', 'Client Zone - invoice (get)');
  reg('CZ_INVOICE_PDF',  'SECURED', '[COLIBRI][FINANCE]', 'Client Zone - invoice PDF');
  reg('CZ_INVOICE_PAY',  'SECURED', '[COLIBRI][FINANCE]', 'Client Zone - record invoice payment');
  reg('CZ_CONTRACT_GET', 'SECURED', '[COLIBRI][FINANCE]', 'Client Zone - contract');

  reg('CZ_OPTION_LIST',  'SECURED', '[COLIBRI][APPADMIN]', 'Client Zone - options (list)');
  reg('CZ_OPTION_TOGGLE','SECURED', '[COLIBRI][APPADMIN]', 'Client Zone - options (toggle)');
  reg('CZ_ADMIN_LIST',   'SECURED', '[COLIBRI][APPADMIN]', 'Client Zone - admins (list)');
  reg('CZ_ADMIN_INVITE', 'SECURED', '[COLIBRI][APPADMIN]', 'Client Zone - admin invite');
  reg('CZ_ADMIN_ROLES',  'SECURED', '[COLIBRI][APPADMIN]', 'Client Zone - admin roles');
  reg('CZ_ADMIN_REVOKE', 'SECURED', '[COLIBRI][APPADMIN]', 'Client Zone - admin revoke');

  reg('CZ_TICKET_LIST',  'SECURED', '[COLIBRI][SUPPORT]', 'Client Zone - tickets (list)');
  reg('CZ_TICKET_GET',   'SECURED', '[COLIBRI][SUPPORT]', 'Client Zone - ticket (get)');
  reg('CZ_TICKET_CREATE','SECURED', '[COLIBRI][SUPPORT]', 'Client Zone - ticket (create)');

  reg('CZ_DATA_EXPORT',  'SECURED', '[COLIBRI][DATA]', 'Client Zone - GDPR export');
  reg('CZ_DATA_DELETE',  'SECURED', '[COLIBRI][DATA]', 'Client Zone - GDPR delete');

  reg('CZ_SETTINGS_GET', 'SECURED', '[COLIBRI][APPADMIN]', 'Client Zone - settings (read)');
  reg('CZ_SETTINGS_SAVE','SECURED', '[COLIBRI][APPADMIN]', 'Client Zone - settings (save)');
  reg('CZ_CONTACT_LIST', 'SECURED', null, 'Client Zone - key contacts (read, any [COLIBRI])');
  reg('CZ_POPAY_CONTACTS','SECURED', null, 'Client Zone - Popay contacts by legislation');
  reg('CZ_CONTACT_SAVE', 'SECURED', '[COLIBRI][APPADMIN]', 'Client Zone - key contact (save)');
  reg('CZ_LOGO_GET',     'SECURED', null, 'Client Zone - company logo (read, any [COLIBRI])');
  reg('CZ_LOGO_SAVE',    'SECURED', '[COLIBRI][APPADMIN]', 'Client Zone - company logo (save)');
  reg('CZ_MYTHEME_SET',  'SECURED', null, 'Client Zone - per-user look override (any [COLIBRI])');

  commit;
  dbms_output.put_line('[klb-registry] seeded.');
end;
/
