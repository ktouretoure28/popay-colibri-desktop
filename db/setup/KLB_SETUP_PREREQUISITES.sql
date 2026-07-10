--------------------------------------------------------------------------------
-- Script : KLB_SETUP_PREREQUISITES.sql
-- Theme  : Deployment setup / seed data (Colibri Desktop)
-- Role   : Idempotent prerequisites:
--            1. the 7 Colibri Desktop responsibilities (base + 6 role responsibilities)
--               hosted in the 'Popay Super User' APEX app; base [COLIBRI] gets TYPRESP=GTN;
--            2. the admin provisioning user 'khadim_dev';
--            3. grant 'Popay Super User' on 'Start Company' to that user.
--          Safe to re-run. NOTE: change c_admin_pwd before any non-dev environment.
--------------------------------------------------------------------------------
set serveroutput on
declare
  c_admin_user     constant varchar2(64) := 'khadim_dev';
  c_admin_email    constant varchar2(64) := 'khadim_dev@popay.com';
  c_admin_pwd      constant varchar2(64) := 'Khadim#Dev2026';   -- CHANGE outside dev
  c_admin_company  constant varchar2(64) := 'Start Company';
  c_super_resp     constant varchar2(64) := 'Popay Super User';

  type t_resp is table of varchar2(64);
  -- Base first; the base gets employee access (GTN).
  l_resps constant t_resp := t_resp(
      '[COLIBRI]'
    , '[COLIBRI][APPADMIN]'
    , '[COLIBRI][FINANCE]'
    , '[COLIBRI][SUPPORT]'
    , '[COLIBRI][DATA]'
    , '[COLIBRI][SELFEMP]'
    , '[COLIBRI][SELFMGR]');

  l_super_resp_id   number;
  l_app_id          number;
  l_workspace       varchar2(256);
  l_typresp_param   number;
  l_resp_id         number;
  l_cnt             number;
  l_user_id         number;
  l_comp_id         number;
  l_payroll_id      number;
  l_user_payroll_id number;
begin
  -- Reference app / workspace from the existing super-user responsibility.
  select r.resp_id, r.app_id, a.workspace
    into l_super_resp_id, l_app_id, l_workspace
    from ppy_apex_sec_resp_t r
    join apex_applications a on a.application_id = r.app_id
   where upper(r.resp_name) = upper(c_super_resp) and rownum = 1;

  ------------------------------------------------------------------------
  -- 1) The 7 Colibri Desktop responsibilities (create if missing)
  ------------------------------------------------------------------------
  for i in 1 .. l_resps.count loop
    select count(*) into l_cnt from ppy_apex_sec_resp_t
     where upper(resp_name) = upper(l_resps(i));
    if l_cnt = 0 then
      ppy_apex_sec_resp_api.create_responsability(
          p_resp_name          => l_resps(i)
        , p_start_date         => trunc(sysdate)
        , p_end_date           => null
        , p_app_id             => l_app_id
        , p_active_flag        => 'Y'
        , p_default_page_id    => 1
        , p_emp_filter_enabled => 'Y');
      dbms_output.put_line('[klb-setup] responsibility created: ' || l_resps(i));
    else
      dbms_output.put_line('[klb-setup] responsibility exists: ' || l_resps(i));
    end if;
  end loop;

  -- 1b) Base [COLIBRI] gets TYPRESP=GTN (full employee access), like the mobile base.
  begin
    select resp_id into l_resp_id from ppy_apex_sec_resp_t
     where upper(resp_name) = upper('[COLIBRI]') and rownum = 1;
    select id_param into l_typresp_param from ppy_apex_sec_parameters_v
     where code_param = 'TYPRESP' and app_id = l_app_id and rownum = 1;
    insert into ppy_apex_sec_param_profils_t (id_param, type_profil, id_profil, valeur)
    select l_typresp_param, 'RP', l_resp_id, 'GTN' from dual
     where not exists (select 1 from ppy_apex_sec_param_profils_t
                        where id_param = l_typresp_param and id_profil = l_resp_id);
    dbms_output.put_line('[klb-setup] [COLIBRI] TYPRESP=GTN ensured (resp ' || l_resp_id || ').');
  end;

  ------------------------------------------------------------------------
  -- 2) admin user 'khadim_dev' (create if missing)
  ------------------------------------------------------------------------
  begin
    select user_id into l_user_id from wwv_flow_users
     where upper(user_name) = upper(c_admin_user) and rownum = 1;
    dbms_output.put_line('[klb-setup] user ' || c_admin_user || ' exists (id ' || l_user_id || ').');
  exception
    when no_data_found then
      l_user_id := ppy_apex_sec_users_api.create_user(
          p_login => c_admin_user, p_prenom => 'Khadim', p_nom => 'Dev'
        , p_description => 'Colibri provisioning admin', p_email => c_admin_email
        , p_web_password => c_admin_pwd, p_workspace => l_workspace
        , p_account_expiry => null, p_account_locked => 'N'
        , p_change_password_on_first_use => 'N', p_dev_priv => null, p_send_notif => 'N');
      dbms_output.put_line('[klb-setup] user ' || c_admin_user || ' created (id ' || l_user_id || ').');
  end;

  ------------------------------------------------------------------------
  -- 3) grant 'Popay Super User' on 'Start Company' to the admin user
  ------------------------------------------------------------------------
  l_comp_id := sys_utilities_pkg.company_name_2_id(c_admin_company);
  select payroll_id into l_payroll_id from (
    select payroll_id from pay_payrolls where comp_id = l_comp_id order by payroll_id)
   where rownum = 1;

  klb_session_pkg.set_context(
    p_user_name => c_admin_user, p_comp_name => c_admin_company, p_resp_name => c_super_resp);

  select count(*) into l_cnt from ppy_apex_sec_user_resp_t
   where user_id = l_user_id and resp_id = l_super_resp_id;
  if l_cnt = 0 then
    l_user_payroll_id := per_sec_group_profils_pkg.add_payroll_authorisation(
        p_user_id => l_user_id, p_payroll_id => l_payroll_id, p_start_date => trunc(sysdate));
    per_sec_group_profils_pkg.add_resp_authorisation(
        p_user_id => l_user_id, p_resp_id => l_super_resp_id
      , p_user_payroll_id => l_user_payroll_id, p_auto_attribution_flag => 'Y'
      , p_start_date => trunc(sysdate));
    dbms_output.put_line('[klb-setup] granted ' || c_super_resp || ' to ' || c_admin_user || '.');
  else
    dbms_output.put_line('[klb-setup] ' || c_admin_user || ' already has ' || c_super_resp || '.');
  end if;

  commit;
end;
/
