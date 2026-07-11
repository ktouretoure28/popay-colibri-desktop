--------------------------------------------------------------------------------
-- Package : KLB_AUTH_PKG  (body)
-- Theme   : Authentication / Login (Colibri Desktop)
--------------------------------------------------------------------------------
create or replace package body klb_auth_pkg as

  --------------------------------------------------------------------------
  procedure generate_error(
    p_err_msg   varchar2
  ) is
  begin
    apex_json.open_object;
    apex_json.write('status', 'Error');
    apex_json.write('message', 'Error: ' || p_err_msg);
    apex_json.close_all;
  end generate_error;

  -- All DML on klb_authentication_t goes through KLB_AUTHENTICATION_TAPI, in
  -- autonomous transactions so the trace/lockout survives a caller rollback.

  --------------------------------------------------------------------------
  -- Creates an authentication trace row. Returns the new auth_id.
  --------------------------------------------------------------------------
  function create_auth(
    p_user_name   varchar2
  , p_status      varchar2
  , p_err_msg     varchar2
  ) return number is
    pragma autonomous_transaction;
    l_row   klb_authentication_t%rowtype;
    l_id    number;
  begin
    l_row.user_name      := p_user_name;
    l_row.remote_ip_addr := owa_util.get_cgi_env('REMOTE_ADDR');
    l_row.auth_status    := p_status;
    l_row.err_msg        := p_err_msg;
    l_id := klb_authentication_tapi.create_row(p_row => l_row);
    commit;
    return l_id;
  end create_auth;

  --------------------------------------------------------------------------
  procedure update_auth_status(
    p_auth_id   number
  , p_status    varchar2
  , p_err_msg   varchar2
  ) is
    pragma autonomous_transaction;
    l_row   klb_authentication_t%rowtype;
  begin
    l_row := klb_authentication_tapi.read_row(p_auth_id => p_auth_id);
    l_row.auth_status := p_status;
    l_row.err_msg     := p_err_msg;
    klb_authentication_tapi.update_row(p_row => l_row);
    commit;
  end update_auth_status;

  --------------------------------------------------------------------------
  -- Records the resolved company + base responsibility on the auth row,
  -- WITHOUT flipping the status to OK (the 2FA path stays pending until the
  -- OTP is verified). write_login_success reads these fields back.
  --------------------------------------------------------------------------
  procedure record_resolution(
    p_auth_id     number
  , p_user_id     number
  , p_comp_id     number
  , p_comp_name   varchar2
  , p_resp_id     number
  , p_resp_name   varchar2
  ) is
    pragma autonomous_transaction;
    l_row   klb_authentication_t%rowtype;
  begin
    l_row := klb_authentication_tapi.read_row(p_auth_id => p_auth_id);
    l_row.err_msg   := null;
    l_row.user_id   := p_user_id;
    l_row.comp_id   := p_comp_id;
    l_row.comp_name := p_comp_name;
    l_row.resp_id   := p_resp_id;
    l_row.resp_name := p_resp_name;
    klb_authentication_tapi.update_row(p_row => l_row);
    commit;
  end record_resolution;

  --------------------------------------------------------------------------
  procedure mark_mfa_verified(
    p_auth_id   number
  ) is
    pragma autonomous_transaction;
    l_row   klb_authentication_t%rowtype;
  begin
    l_row := klb_authentication_tapi.read_row(p_auth_id => p_auth_id);
    l_row.auth_status := 'OK';
    l_row.mfa_state   := 'VERIFIED';
    l_row.err_msg     := null;
    klb_authentication_tapi.update_row(p_row => l_row);
    commit;
  end mark_mfa_verified;

  --------------------------------------------------------------------------
  -- Recent failure count (sliding window) since the last success.
  --------------------------------------------------------------------------
  function count_recent_failures(
    p_email   varchar2
  ) return pls_integer is
    l_count        pls_integer;
    l_last_success date;
  begin
    select max(creation_date)
      into l_last_success
      from klb_authentication_t
     where upper(user_name) = upper(p_email)
       and auth_status = 'OK';

    select count(*)
      into l_count
      from klb_authentication_t
     where upper(user_name) = upper(p_email)
       and auth_status in ('ERR', 'FORBIDDEN')
       and creation_date > sysdate - (c_lock_window_min / 1440)
       and creation_date > nvl(l_last_success, sysdate - 36500);

    return l_count;
  end count_recent_failures;

  --------------------------------------------------------------------------
  function is_auth_valid(
    p_auth_id   number
  ) return number is
    l_status   klb_authentication_t.auth_status%type;
  begin
    select auth_status
      into l_status
      from klb_authentication_t
     where auth_id = p_auth_id;

    return case when l_status = 'OK' then 1 else 0 end;
  exception
    when others then
      return 0;
  end is_auth_valid;

  --------------------------------------------------------------------------
  -- Sets the APEX workspace for the responsibility's hosting application
  -- (required for apex_util.is_login_password_valid / init_user_session).
  --------------------------------------------------------------------------
  procedure set_workspace_for_app(
    p_app_id   number
  ) is
    l_workspace   apex_applications.workspace%type;
  begin
    select workspace
      into l_workspace
      from apex_applications
     where application_id = p_app_id
       and rownum = 1;

    apex_util.set_workspace(p_workspace => l_workspace);
    apex_util.set_security_group_id(
      p_security_group_id => apex_util.find_security_group_id(p_workspace => l_workspace));
  end set_workspace_for_app;

  --------------------------------------------------------------------------
  -- Full user validation. Returns:
  --   true  -> credentials valid AND Colibri responsibility present
  --   false -> p_status set ('401' credentials / '403' no access)
  --------------------------------------------------------------------------
  function valider_utilisateur(
    p_email       varchar2
  , p_password    varchar2
  , p_user_id     out number
  , p_comp_id     out number
  , p_comp_name   out varchar2
  , p_resp_id     out number
  , p_resp_name   out varchar2
  , p_status      out varchar2
  , p_message     out varchar2
  ) return boolean is
    l_app_id    number;
    l_status    varchar2(4000);
    l_message   varchar2(4000);
  begin
    -- 1) Required responsibility ('Colibri') -> resp_id + app_id
    begin
      select resp_id, app_id
        into p_resp_id, l_app_id
        from ppy_apex_sec_resp_t
       where upper(resp_name) = upper(g_responsibility)
         and nvl(active_flag, 'Y') = 'Y'
         and rownum = 1;
      p_resp_name := g_responsibility;
    exception
      when no_data_found then
        -- Responsibility not configured server-side: reveal nothing.
        p_status  := '401';
        p_message := 'Incorrect e-mail or password.';
        return false;
    end;

    -- 2) APEX workspace (for password validation)
    set_workspace_for_app(p_app_id => l_app_id);

    -- 3) Does the user exist in wwv_flow_users?
    begin
      select user_id
        into p_user_id
        from wwv_flow_users
       where upper(user_name) = upper(p_email)
         and rownum = 1;
    exception
      when no_data_found then
        p_status  := '401';
        p_message := 'Incorrect e-mail or password.';
        return false;
    end;

    -- 4) Does the user hold the Colibri responsibility? -> company.
    --    1 record expected; if several, take the first company (default first).
    begin
      select comp_id, comp_name
        into p_comp_id, p_comp_name
        from (
          select c.comp_id, c.comp_name
            from ppy_apex_sec_user_resp_t      ur
            join ppy_apex_sec_user_payrolls_v  up on up.user_payroll_id = ur.user_payroll_id
            join pay_payrolls                  pp on pp.payroll_id       = up.payroll_id
            join per_companies                 c  on c.comp_id           = pp.comp_id
           where ur.user_id = p_user_id
             and ur.resp_id = p_resp_id
             and nvl(ur.active_flag, 'Y') = 'Y'
             and nvl(up.active_flag, 'Y') = 'Y'
             and sysdate between nvl(ur.start_date, sysdate - 1)
                             and nvl(ur.end_date,   sysdate + 1)
           order by nvl(ur.default_flag, 'N') desc, ur.user_resp_id
        )
       where rownum = 1;
    exception
      when no_data_found then
        p_status  := '403';
        p_message := 'Access to the Colibri application is not allowed for this account.';
        return false;
    end;

    -- 5) Credential validation through the Popay mechanism (init_user_session),
    --    not the native APEX password. APEX stores usernames upper-cased and
    --    init_user_session matches case-sensitively, so pass the upper-cased e-mail.
    per_tm_ma_clocking_interface_pkg.init_user_session(
      p_user_name       => upper(p_email)
    , p_pwd             => p_password
    , p_resp_name       => g_responsibility
    , p_comp_name       => p_comp_name
    , p_check_access    => 'N'
    , p_det_access_name => null
    , p_status          => l_status
    , p_message         => l_message);

    if nvl(l_status, '200') not in ('200', 'OK') then
      p_status  := '401';
      p_message := 'Incorrect e-mail or password.';
      return false;
    end if;

    p_status := '200';
    return true;
  end valider_utilisateur;

  --------------------------------------------------------------------------
  -- Writes the final success JSON (JWT access + refresh + user block).
  -- Shared with the OTP flow (KLB_OTP_PKG) once 2FA is verified.
  --------------------------------------------------------------------------
  procedure write_login_success(
    p_auth_id   number
  ) is
    l_token       varchar2(4000);
    l_refresh     varchar2(4000);
    l_user_id     number;
    l_user_name   klb_authentication_t.user_name%type;
    l_comp_id     number;
    l_comp_name   klb_authentication_t.comp_name%type;
    l_resp_name   klb_authentication_t.resp_name%type;
  begin
    select user_id, user_name, comp_id, comp_name, resp_name
      into l_user_id, l_user_name, l_comp_id, l_comp_name, l_resp_name
      from klb_authentication_t
     where auth_id = p_auth_id;

    l_token   := klb_jwt_pkg.generer_token(p_auth_id, 'TOKEN');
    l_refresh := klb_jwt_pkg.generer_token(p_auth_id, 'VALIDATE');

    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('token', l_token);
    apex_json.write('refresh_token', l_refresh);
    apex_json.write('expires_in', klb_jwt_pkg.token_timeout_sec);
    apex_json.open_object('user');
    apex_json.write('user_id', l_user_id);
    apex_json.write('email', l_user_name);
    apex_json.write('comp_id', l_comp_id);
    apex_json.write('comp_name', l_comp_name);
    apex_json.write('responsibility', l_resp_name);
    apex_json.close_object;
    apex_json.close_object;
  end write_login_success;

  --------------------------------------------------------------------------
  procedure authentifier(
    p_email     varchar2
  , p_password  varchar2
  , p_auth_id   out number
  , p_status    out varchar2
  , p_message   out varchar2
  , p_force_2fa boolean default false
  ) is
    l_fail        pls_integer;
    l_ok          boolean;
    l_user_id     number;
    l_comp_id     number;
    l_comp_name   varchar2(512);
    l_resp_id     number;
    l_resp_name   varchar2(256);
  begin
    p_status := '200';

    -- 1) Lockout: too many recent failures?
    l_fail := count_recent_failures(p_email);
    if l_fail >= c_max_attempts then
      p_auth_id := create_auth(p_email, 'LOCKED', 'Account locked');
      p_status  := '423';
      p_message := 'Account locked after ' || c_max_attempts
                || ' attempts. Try again in ' || c_lock_window_min || ' minutes.';
      apex_json.open_object;
      apex_json.write('status', '423');
      apex_json.write('message', p_message);
      apex_json.close_object;
      return;
    end if;

    -- 2) Trace the attempt
    p_auth_id := create_auth(p_email, 'PENDING', null);

    -- 3) Validation (user + password + Colibri responsibility)
    l_ok := valider_utilisateur(
              p_email     => p_email
            , p_password  => p_password
            , p_user_id   => l_user_id
            , p_comp_id   => l_comp_id
            , p_comp_name => l_comp_name
            , p_resp_id   => l_resp_id
            , p_resp_name => l_resp_name
            , p_status    => p_status
            , p_message   => p_message);

    if not l_ok then
      update_auth_status(
        p_auth_id => p_auth_id
      , p_status  => case when p_status = '403' then 'FORBIDDEN' else 'ERR' end
      , p_err_msg => p_message);
      apex_json.open_object;
      apex_json.write('status', p_status);
      apex_json.write('message', p_message);
      apex_json.close_object;
      return;
    end if;

    -- 4) Success -> record the resolved company / responsibility on the row.
    record_resolution(
      p_auth_id   => p_auth_id
    , p_user_id   => l_user_id
    , p_comp_id   => l_comp_id
    , p_comp_name => l_comp_name
    , p_resp_id   => l_resp_id
    , p_resp_name => l_resp_name);

    -- 5) 2FA branch: when enabled, send an OTP and return a challenge instead
    --    of the JWT. The access/refresh tokens are issued only after the OTP
    --    is verified (POST auth/otp -> KLB_OTP_PKG.verify_otp).
    -- OTP is requested ONLY when explicitly forced (DEV checkbox). The company
    -- policy (is_mfa_enabled) is kept in code but dormant for now — re-enable by
    -- restoring the "or klb_otp_pkg.is_mfa_enabled(...)" condition below.
    if p_force_2fa then
      p_status := '200';
      klb_otp_pkg.start_challenge(p_auth_id);
      return;
    end if;

    -- 6) No 2FA -> mark active and issue the JWTs.
    mark_mfa_verified(p_auth_id);
    write_login_success(p_auth_id);

  exception
    when others then
      p_status  := '500';
      p_message := 'Server error: ' || sqlerrm;
      begin
        update_auth_status(p_auth_id, 'ERR', p_message);
      exception when others then null; end;
      generate_error(p_message);
  end authentifier;

end klb_auth_pkg;
/
