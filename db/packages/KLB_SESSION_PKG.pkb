--------------------------------------------------------------------------------
-- Package : KLB_SESSION_PKG  (body)
-- Theme   : Application session / security context simulation (Colibri Desktop)
--------------------------------------------------------------------------------
create or replace package body klb_session_pkg as

  procedure set_context(
    p_user_name   varchar2
  , p_comp_name   varchar2
  , p_resp_name   varchar2
  ) is
    l_user_id     number;
    l_comp_id     number;
    l_resp_id     number;
    l_app_id      number;
    l_workspace   apex_applications.workspace%type;
  begin
    -- responsibility name -> resp_id + hosting APEX app
    select resp_id, app_id
      into l_resp_id, l_app_id
      from ppy_apex_sec_resp_t
     where upper(resp_name) = upper(p_resp_name)
       and rownum = 1;

    -- Set the APEX workspace BEFORE querying wwv_flow_users (that view is
    -- filtered by the current security group / workspace).
    select workspace
      into l_workspace
      from apex_applications
     where application_id = l_app_id
       and rownum = 1;

    apex_util.set_workspace(p_workspace => l_workspace);
    apex_util.set_security_group_id(
      p_security_group_id => apex_util.find_security_group_id(p_workspace => l_workspace));

    -- user name -> user_id
    select user_id
      into l_user_id
      from wwv_flow_users
     where upper(user_name) = upper(p_user_name)
       and rownum = 1;

    -- company name -> comp_id
    l_comp_id := sys_utilities_pkg.company_name_2_id(p_comp_name);

    -- Simulate the application session. Both dates = sysdate.
    sys_utilities_pkg.set_session_context(
      p_user_id          => l_user_id
    , p_resp_id          => l_resp_id
    , p_comp_id          => l_comp_id
    , p_date_session     => sysdate
    , p_date_context_app => sysdate);

    -- Expose the resolved context to the theme packages.
    g_ctx_user_id   := l_user_id;
    g_ctx_comp_id   := l_comp_id;
    g_ctx_user_name := p_user_name;
    g_ctx_comp_name := p_comp_name;

    -- Best-effort: populate the APEX session date used by the effective-dated
    -- Popay APIs. set_date_session relies on the APEX runtime (F_DATE_SESSION);
    -- it is a no-op (and harmless) outside a real APEX session.
    begin
      sys_utilities_pkg.set_date_session(p_date_session => trunc(sysdate));
    exception
      when others then null;
    end;
  end set_context;

end klb_session_pkg;
/
