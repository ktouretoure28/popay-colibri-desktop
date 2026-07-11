--------------------------------------------------------------------------------
-- Package : KLB_SESSION_PKG  (body)
-- Theme   : Application session / security context simulation (Colibri Desktop)
--------------------------------------------------------------------------------
create or replace package body klb_session_pkg as

  -- Core: applies the Popay session context for (user, comp_id, resp) and
  -- exposes the resolved ids/names to the theme packages.
  procedure set_ctx(
    p_user_name   varchar2
  , p_comp_id     number
  , p_comp_name   varchar2
  , p_resp_name   varchar2
  ) is
    l_user_id     number;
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

    -- Simulate the application session. Both dates = sysdate.
    sys_utilities_pkg.set_session_context(
      p_user_id          => l_user_id
    , p_resp_id          => l_resp_id
    , p_comp_id          => p_comp_id
    , p_date_session     => sysdate
    , p_date_context_app => sysdate);

    -- Expose the resolved context to the theme packages.
    g_ctx_user_id   := l_user_id;
    g_ctx_comp_id   := p_comp_id;
    g_ctx_user_name := p_user_name;
    g_ctx_comp_name := p_comp_name;

    -- Best-effort: populate the APEX session date used by the effective-dated
    -- Popay APIs. Harmless outside a real APEX session.
    begin
      sys_utilities_pkg.set_date_session(p_date_session => trunc(sysdate));
    exception
      when others then null;
    end;
  end set_ctx;

  --------------------------------------------------------------------------
  procedure set_context(
    p_user_name   varchar2
  , p_comp_name   varchar2
  , p_resp_name   varchar2
  ) is
  begin
    set_ctx(
      p_user_name => p_user_name
    , p_comp_id   => sys_utilities_pkg.company_name_2_id(p_comp_name)
    , p_comp_name => p_comp_name
    , p_resp_name => p_resp_name);
  end set_context;

  --------------------------------------------------------------------------
  procedure set_context_by_comp_id(
    p_user_name   varchar2
  , p_comp_id     number
  , p_resp_name   varchar2
  ) is
    l_comp_name per_companies.comp_name%type;
  begin
    begin
      select comp_name into l_comp_name
        from per_companies where comp_id = p_comp_id and rownum = 1;
    exception
      when no_data_found then l_comp_name := null;
    end;
    set_ctx(
      p_user_name => p_user_name
    , p_comp_id   => p_comp_id
    , p_comp_name => l_comp_name
    , p_resp_name => p_resp_name);
  end set_context_by_comp_id;

end klb_session_pkg;
/
