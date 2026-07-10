--------------------------------------------------------------------------------
-- cleanup_test_data.sql — remove the Colibri Desktop SMOKE-TEST data (DEV only).
-- Scoped to the test rows/companies created during the 2026-07-10 smoke test:
--   klb_ test rows + clbri_subscription #61 + Popay companies 7822/7823/7824
--   (their users via purge_self_users, then the companies via purge_companie).
-- Does NOT touch the [COLIBRI]* responsibilities, khadim_dev, or klb_ structure.
-- Review the comp_ids below before running.
--------------------------------------------------------------------------------
set serveroutput on
set feedback off
declare
  l_comps sys.odcinumberlist := sys.odcinumberlist(7822, 7823, 7824);
begin
  klb_session_pkg.set_context;   -- admin context (KHADIM_DEV / Popay Super User)

  delete from klb_onb_task_t        where instance_id in (select instance_id from klb_instance_t where comp_id in (7823,7824));
  delete from klb_instance_t        where comp_id in (7823,7824);
  delete from klb_authentication_t  where upper(user_name) like 'COLIBRI.%@POPAY.COM';
  delete from klb_provision_error_t where upper(email) like 'COLIBRI.%@POPAY.COM';
  delete from klb_pwd_reset_t       where upper(email) like 'COLIBRI.%@POPAY.COM';
  delete from clbri_subscription    where subscription_id = 61;
  dbms_output.put_line('[cleanup] klb_/clbri test rows deleted.');

  -- per_companies_api.purge_companie does NOT remove the APEX company<->app link
  -- (per_company_apps), and that table has no delete API/TAPI: remove it here so
  -- the purge below is not blocked by PER_COMPANY_APPS_FK1.
  delete from per_company_apps where comp_id in (7822, 7823, 7824);
  dbms_output.put_line('[cleanup] per_company_apps links deleted: ' || sql%rowcount);
  commit;

  for i in 1 .. l_comps.count loop
    begin
      ppy_apex_sec_users_api.purge_self_users(p_comp_id => l_comps(i));
      dbms_output.put_line('[cleanup] users purged for comp ' || l_comps(i));
    exception when others then dbms_output.put_line('[cleanup] users ' || l_comps(i) || ' -> ' || sqlerrm); end;
    begin
      per_companies_api.purge_companie(p_comp_id => l_comps(i));
      dbms_output.put_line('[cleanup] company purged ' || l_comps(i));
    exception when others then dbms_output.put_line('[cleanup] company ' || l_comps(i) || ' -> ' || sqlerrm); end;
  end loop;
  commit;
end;
/
prompt == VERIFY ==
select 'klb_instance_left' t, count(*) n from klb_instance_t
union all select 'companies_left', count(*) from per_companies where comp_id in (7822,7823,7824);
