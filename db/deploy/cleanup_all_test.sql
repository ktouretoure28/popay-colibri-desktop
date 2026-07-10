--------------------------------------------------------------------------------
-- cleanup_all_test.sql — DEV only. Purge EVERY Colibri Desktop instance and clear
-- all klb_ transactional tables. Use to reset the DEV environment after testing.
-- Dynamically purges each company referenced in klb_instance_t (users + company),
-- removes the APEX company<->app links, then clears the klb_ tables.
-- Review before running; this is destructive (all klb_ data + those companies).
--------------------------------------------------------------------------------
set serveroutput on
set feedback off
begin
  klb_session_pkg.set_context;   -- admin context
  for c in (select comp_id from klb_instance_t) loop
    begin delete from per_company_apps where comp_id = c.comp_id; exception when others then null; end;
    begin ppy_apex_sec_users_api.purge_self_users(p_comp_id => c.comp_id); exception when others then null; end;
    begin per_companies_api.purge_companie(p_comp_id => c.comp_id);
      dbms_output.put_line('[cleanup] company purged ' || c.comp_id);
    exception when others then dbms_output.put_line('[cleanup] company ' || c.comp_id || ' -> ' || sqlerrm); end;
  end loop;
  delete from klb_onb_task_t; delete from klb_invoice_t; delete from klb_option_t;
  delete from klb_ticket_t; delete from klb_data_request_t; delete from klb_setting_t;
  delete from klb_contact_t; delete from klb_instance_t; delete from klb_authentication_t;
  delete from klb_provision_error_t; delete from klb_pwd_reset_t; delete from klb_onboarding_draft_t;
  commit;
  dbms_output.put_line('[cleanup] done.');
end;
/
select 'klb_instances_left' t, count(*) n from klb_instance_t;
