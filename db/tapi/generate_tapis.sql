--------------------------------------------------------------------------------
-- Script : generate_tapis.sql
-- Theme  : Generate the Table APIs (TAPI) for every klb_ table (Colibri Desktop)
-- Role   : Uses UTIL.OM_TAPIGEN. Naming: table name minus a trailing "_T",
--          plus "_TAPI" (KLB_INSTANCE_T -> KLB_INSTANCE_TAPI). Numeric PKs use a
--          sequence (OM_TAPIGEN does not accept identity BY DEFAULT). Row-version
--          (optimistic lock) column = lock_number.
--          RUN ONLY AT DEPLOYMENT (modifies the DB), after tables + sequences,
--          before the klb_ package bodies that call the TAPIs.
--------------------------------------------------------------------------------
set serveroutput on
declare
  type t_row is record (tab varchar2(128), seq varchar2(128));
  type t_list is table of t_row;
  l_list t_list := t_list(
      t_row('KLB_AUTHENTICATION_T',   'KLB_AUTHENTICATION_SEQ')
    , t_row('KLB_ONBOARDING_DRAFT_T', 'KLB_ONBOARDING_DRAFT_SEQ')
    , t_row('KLB_INSTANCE_T',         'KLB_INSTANCE_SEQ')
    , t_row('KLB_ONB_TASK_T',         'KLB_ONB_TASK_SEQ')
    , t_row('KLB_INVOICE_T',          'KLB_INVOICE_SEQ')
    , t_row('KLB_OPTION_T',           'KLB_OPTION_SEQ')
    , t_row('KLB_TICKET_T',           'KLB_TICKET_SEQ')
    , t_row('KLB_DATA_REQUEST_T',     'KLB_DATA_REQUEST_SEQ')
    , t_row('KLB_PROVISION_ERROR_T',  'KLB_PROVISION_ERROR_SEQ')
    , t_row('KLB_PWD_RESET_T',        'KLB_PWD_RESET_SEQ')
    , t_row('KLB_SETTING_T',          'KLB_SETTING_SEQ')
    , t_row('KLB_CONTACT_T',          'KLB_CONTACT_SEQ')
    , t_row('KLB_MODULE_T',           'KLB_MODULE_SEQ')
    , t_row('KLB_MODULE_LEG_T',       'KLB_MODULE_LEG_SEQ')
    , t_row('KLB_LEGISLATION_T',      'KLB_LEGISLATION_SEQ')
    , t_row('KLB_POPAY_CONTACT_T',    'KLB_POPAY_CONTACT_SEQ')
    , t_row('KLB_API_REGISTRY_T',     null)   -- natural PK (procedure_name): no sequence
  );
  l_api_name varchar2(128);
begin
  for i in 1 .. l_list.count loop
    l_api_name := regexp_replace(l_list(i).tab, '_T$', '') || '_TAPI';
    util.om_tapigen.compile_api(
        p_table_name                 => l_list(i).tab
      , p_enable_insertion_of_rows   => true
      , p_enable_update_of_rows      => true
      , p_enable_deletion_of_rows    => true
      , p_enable_getter_and_setter   => true
      , p_return_row_instead_of_pk   => false
      , p_api_name                   => l_api_name
      , p_sequence_name              => l_list(i).seq
      , p_row_version_column_mapping => 'lock_number'
    );
    dbms_output.put_line('[klb-tapi] ' || l_list(i).tab || ' -> ' || l_api_name);
  end loop;
  commit;
end;
/
