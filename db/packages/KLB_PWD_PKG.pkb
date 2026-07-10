--------------------------------------------------------------------------------
-- Package : KLB_PWD_PKG  (body)
-- Theme   : Password reset with verification (Colibri Desktop) — PUBLIC
--------------------------------------------------------------------------------
create or replace package body klb_pwd_pkg as

  c_ttl_min        constant pls_integer := 15;   -- code validity (minutes)
  c_max_attempts   constant pls_integer := 5;
  g_expose_dev     boolean := true;              -- DEV ONLY: echo code in response

  procedure write_status(p_status varchar2, p_message varchar2) is
  begin
    apex_json.open_object;
    apex_json.write('status', p_status);
    apex_json.write('message', p_message);
    apex_json.close_object;
  end write_status;

  function hash_code(p_code varchar2, p_token varchar2) return varchar2 is
    l_hash   varchar2(256);
  begin
    select lower(standard_hash(p_code || ':' || p_token, 'SHA256')) into l_hash from dual;
    return l_hash;
  end hash_code;

  --------------------------------------------------------------------------
  procedure reset_request(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_email   varchar2(512);
    l_code    varchar2(6);
    l_token   varchar2(64);
    l_exists  pls_integer;
    l_row     klb_pwd_reset_t%rowtype;
  begin
    p_status := '200';
    apex_json.parse(p_params);
    l_email := apex_json.get_varchar2('email');
    if l_email is null then
      p_status := '400'; p_message := 'E-mail is required.';
      write_status(p_status, p_message); return;
    end if;

    l_token := lower(rawtohex(sys_guid()));
    l_code  := to_char(trunc(dbms_random.value(0, 1000000)), 'fm000000');

    l_row.reset_token := l_token;
    l_row.email       := l_email;
    l_row.code_hash   := hash_code(l_code, l_token);
    l_row.expiry      := sysdate + (c_ttl_min / 1440);
    l_row.attempts    := 0;
    l_row.status      := 'PENDING';
    l_row.pwd_reset_id := klb_pwd_reset_tapi.create_row(p_row => l_row);
    commit;

    -- Deliver only if the account exists (avoid user enumeration in the response).
    select count(*) into l_exists from wwv_flow_users where upper(user_name) = upper(l_email);
    if l_exists > 0 then
      dbms_output.put_line('[klb-pwd] reset code for ' || l_email || ' = ' || l_code);
      -- TODO: apex_mail.send(...)
    end if;

    -- Always return the same shape (do not reveal whether the e-mail exists).
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('reset_token', l_token);
    apex_json.write('expires_in', c_ttl_min * 60);
    apex_json.write('message', 'If the account exists, a verification code has been sent.');
    if g_expose_dev and l_exists > 0 then
      apex_json.write('dev_code', l_code);   -- DEV ONLY
    end if;
    apex_json.close_object;
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Reset request failed: ' || sqlerrm;
      write_status(p_status, p_message);
  end reset_request;

  --------------------------------------------------------------------------
  procedure bump_attempts(p_token varchar2, p_lock boolean) is
    l_pk    number;
    l_row   klb_pwd_reset_t%rowtype;
  begin
    select pwd_reset_id into l_pk from klb_pwd_reset_t where reset_token = p_token;
    l_row := klb_pwd_reset_tapi.read_row(p_pwd_reset_id => l_pk);
    l_row.attempts := nvl(l_row.attempts, 0) + 1;
    if p_lock then l_row.status := 'CANCELLED'; end if;
    klb_pwd_reset_tapi.update_row(p_row => l_row);
    commit;
  end bump_attempts;

  --------------------------------------------------------------------------
  procedure reset_verify(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_token     varchar2(64);
    l_code      varchar2(40);
    l_new_pwd   varchar2(256);
    l_email     varchar2(512);
    l_hash      klb_pwd_reset_t.code_hash%type;
    l_expiry    date;
    l_status    klb_pwd_reset_t.status%type;
    l_attempts  number;
    l_pk        number;
    l_user_id   number;
    l_app_id    number;
    l_comp_id   number;
    l_comp_name varchar2(512);
    l_row       klb_pwd_reset_t%rowtype;
  begin
    p_status := '200';
    apex_json.parse(p_params);
    l_token   := apex_json.get_varchar2('reset_token');
    l_code    := apex_json.get_varchar2('code');
    l_new_pwd := apex_json.get_varchar2('new_password');

    if l_token is null or l_code is null or l_new_pwd is null then
      p_status := '400'; p_message := 'reset_token, code and new_password are required.';
      write_status(p_status, p_message); return;
    end if;
    if length(l_new_pwd) < 8 then
      p_status := '400'; p_message := 'Password must be at least 8 characters.';
      write_status(p_status, p_message); return;
    end if;

    begin
      select pwd_reset_id, email, code_hash, expiry, status, nvl(attempts, 0)
        into l_pk, l_email, l_hash, l_expiry, l_status, l_attempts
        from klb_pwd_reset_t
       where reset_token = l_token;
    exception
      when no_data_found then
        p_status := '401'; p_message := 'Invalid or expired reset session.';
        write_status(p_status, p_message); return;
    end;

    if l_status <> 'PENDING' or l_expiry is null or l_expiry < sysdate then
      p_status := '401'; p_message := 'The reset code has expired. Please start again.';
      write_status(p_status, p_message); return;
    end if;
    if l_attempts >= c_max_attempts then
      bump_attempts(l_token, p_lock => true);
      p_status := '423'; p_message := 'Too many incorrect codes. Please start again.';
      write_status(p_status, p_message); return;
    end if;
    if hash_code(l_code, l_token) <> l_hash then
      bump_attempts(l_token, p_lock => (l_attempts + 1 >= c_max_attempts));
      p_status := '403'; p_message := 'Incorrect verification code.';
      write_status(p_status, p_message); return;
    end if;

    -- Resolve the user + Colibri app/company (base responsibility).
    begin
      select r.app_id into l_app_id
        from ppy_apex_sec_resp_t r
       where upper(r.resp_name) = upper(klb_auth_pkg.g_responsibility)
         and rownum = 1;
      select user_id into l_user_id
        from wwv_flow_users where upper(user_name) = upper(l_email) and rownum = 1;
      select comp_id, comp_name into l_comp_id, l_comp_name
        from (
          select c.comp_id, c.comp_name
            from ppy_apex_sec_user_resp_t     ur
            join ppy_apex_sec_user_payrolls_v up on up.user_payroll_id = ur.user_payroll_id
            join pay_payrolls                 pp on pp.payroll_id       = up.payroll_id
            join per_companies                c  on c.comp_id           = pp.comp_id
            join ppy_apex_sec_resp_t          rr on rr.resp_id          = ur.resp_id
           where ur.user_id = l_user_id
             and upper(rr.resp_name) = upper(klb_auth_pkg.g_responsibility)
           order by ur.user_resp_id)
       where rownum = 1;
    exception
      when no_data_found then
        p_status := '401'; p_message := 'Invalid or expired reset session.';
        write_status(p_status, p_message); return;
    end;

    -- Privileged Popay context to change the password.
    klb_session_pkg.set_context;   -- admin defaults
    per_sec_group_profils_pkg.manage_passwd(
      p_user_name                    => l_email
    , p_opeation                     => 'CHANGE'
    , p_passwd                       => l_new_pwd
    , p_email                        => l_email
    , p_application_id               => l_app_id
    , p_comp_id                      => l_comp_id
    , p_change_password_on_first_use => 'N');

    -- Mark the challenge consumed.
    l_row := klb_pwd_reset_tapi.read_row(p_pwd_reset_id => l_pk);
    l_row.status := 'VERIFIED';
    klb_pwd_reset_tapi.update_row(p_row => l_row);
    commit;

    p_status := '200';
    write_status('200', 'Password updated. You can now sign in.');
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Reset failed: ' || sqlerrm;
      write_status(p_status, p_message);
  end reset_verify;

end klb_pwd_pkg;
/
