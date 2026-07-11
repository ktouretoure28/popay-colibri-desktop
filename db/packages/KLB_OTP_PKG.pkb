--------------------------------------------------------------------------------
-- Package : KLB_OTP_PKG  (body)
-- Theme   : Two-factor authentication / one-time password (Colibri Desktop)
--------------------------------------------------------------------------------
create or replace package body klb_otp_pkg as

  c_otp_ttl_min       constant pls_integer := 10;   -- OTP validity (minutes)
  c_max_otp_attempts  constant pls_integer := 5;    -- wrong-code tries before lock
  g_default_mfa_enabled        boolean := false;    -- global default until per-account policy
  g_expose_dev_otp             boolean := true;     -- DEV ONLY: echo code in response

  --------------------------------------------------------------------------
  -- SHA-256 hex hash of (code || auth_id) so the stored hash is salted per row.
  -- Uses STANDARD_HASH (no dbms_crypto grant required).
  --------------------------------------------------------------------------
  function hash_code(
    p_code      varchar2
  , p_auth_id   number
  ) return varchar2 is
    l_hash   varchar2(256);
  begin
    select lower(standard_hash(p_code || ':' || to_char(p_auth_id), 'SHA256'))
      into l_hash from dual;
    return l_hash;
  end hash_code;

  --------------------------------------------------------------------------
  function is_mfa_enabled(
    p_user_id   number
  , p_comp_id   number
  ) return boolean is
    l_cnt pls_integer;
  begin
    -- 2FA is enforced when ANY company the user has [COLIBRI] on requires it
    -- (company setting "twofa" in klb_setting_t.payload). Account-level policy:
    -- if one of the user's companies mandates 2FA, the login must pass an OTP.
    select count(*) into l_cnt
      from klb_setting_t   s
      join klb_instance_t  i on i.instance_id = s.instance_id
     where lower(json_value(s.payload, '$.twofa')) in ('true', 'y', '1')
       and exists (
         select 1
           from ppy_apex_sec_user_resp_t     ur
           join ppy_apex_sec_resp_t          rr on rr.resp_id = ur.resp_id
           join ppy_apex_sec_user_payrolls_v up on up.user_payroll_id = ur.user_payroll_id
           join pay_payrolls                 pp on pp.payroll_id = up.payroll_id
          where ur.user_id = p_user_id
            and rr.resp_name = '[COLIBRI]'
            and pp.comp_id = i.comp_id
            and nvl(ur.active_flag, 'Y') = 'Y');
    return l_cnt > 0;
  exception
    when others then
      return g_default_mfa_enabled;   -- fail safe to the global default
  end is_mfa_enabled;

  --------------------------------------------------------------------------
  -- Delivery hook. DEV: dbms_output only. PROD: send by e-mail / SMS.
  --------------------------------------------------------------------------
  procedure deliver(
    p_auth_id   number
  , p_code      varchar2
  ) is
    l_email   klb_authentication_t.user_name%type;
  begin
    select user_name into l_email
      from klb_authentication_t where auth_id = p_auth_id;
    dbms_output.put_line('[klb-otp] OTP for ' || l_email || ' = ' || p_code
                         || ' (valid ' || c_otp_ttl_min || ' min)');
    -- TODO: apex_mail.send(...) / SMS gateway.
  end deliver;

  --------------------------------------------------------------------------
  procedure store_challenge(
    p_auth_id   number
  , p_code      varchar2
  ) is
    pragma autonomous_transaction;
    l_row   klb_authentication_t%rowtype;
  begin
    l_row := klb_authentication_tapi.read_row(p_auth_id => p_auth_id);
    l_row.mfa_state    := 'PENDING_OTP';
    l_row.auth_status  := 'MFA';
    l_row.otp_hash     := hash_code(p_code, p_auth_id);
    l_row.otp_expiry   := sysdate + (c_otp_ttl_min / 1440);
    l_row.otp_attempts := 0;
    klb_authentication_tapi.update_row(p_row => l_row);
    commit;
  end store_challenge;

  --------------------------------------------------------------------------
  procedure bump_attempts(
    p_auth_id   number
  , p_lock      boolean
  ) is
    pragma autonomous_transaction;
    l_row   klb_authentication_t%rowtype;
  begin
    l_row := klb_authentication_tapi.read_row(p_auth_id => p_auth_id);
    l_row.otp_attempts := nvl(l_row.otp_attempts, 0) + 1;
    if p_lock then
      l_row.auth_status := 'LOCKED';
    end if;
    klb_authentication_tapi.update_row(p_row => l_row);
    commit;
  end bump_attempts;

  --------------------------------------------------------------------------
  procedure start_challenge(
    p_auth_id   number
  ) is
    l_code        varchar2(6);
    l_mfa_token   varchar2(4000);
  begin
    -- 6-digit numeric code, zero-padded.
    l_code := to_char(trunc(dbms_random.value(0, 1000000)), 'fm000000');

    store_challenge(p_auth_id, l_code);
    deliver(p_auth_id, l_code);

    l_mfa_token := klb_jwt_pkg.generer_token(p_auth_id, 'MFA');

    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('otp_required', true);
    apex_json.write('mfa_token', l_mfa_token);
    apex_json.write('expires_in', c_otp_ttl_min * 60);
    apex_json.write('message', 'A verification code has been sent.');
    if g_expose_dev_otp then
      apex_json.write('dev_otp', l_code);   -- DEV ONLY
    end if;
    apex_json.close_object;
  end start_challenge;

  --------------------------------------------------------------------------
  procedure verify_otp(
    p_code      varchar2
  , p_status    out varchar2
  , p_message   out varchar2
  ) is
    l_auth_id     number;
    l_token_str   varchar2(4000);
    l_hash        klb_authentication_t.otp_hash%type;
    l_expiry      klb_authentication_t.otp_expiry%type;
    l_state       klb_authentication_t.mfa_state%type;
    l_attempts    number;
  begin
    p_status := '200';

    if p_code is null then
      p_status  := '400';
      p_message := 'Verification code is required.';
      klb_auth_pkg.generate_error(p_message);
      return;
    end if;

    -- The MFA challenge token carries the auth_id. It is NOT an access token,
    -- and its auth row is still in the 'MFA' state, so decode without the
    -- active-session check.
    l_token_str := owa_util.get_cgi_env('Authorization');
    if klb_jwt_pkg.decode_token(l_token_str, 'MFA', l_auth_id) <> 1 then
      p_status  := '401';
      p_message := 'Invalid or expired verification session.';
      return;   -- decode_token already wrote the error JSON
    end if;

    select otp_hash, otp_expiry, mfa_state, nvl(otp_attempts, 0)
      into l_hash, l_expiry, l_state, l_attempts
      from klb_authentication_t
     where auth_id = l_auth_id;

    if l_state <> 'PENDING_OTP' then
      p_status  := '401';
      p_message := 'No pending verification for this session.';
      klb_auth_pkg.generate_error(p_message);
      return;
    end if;

    if l_expiry is null or l_expiry < sysdate then
      p_status  := '401';
      p_message := 'The verification code has expired. Please log in again.';
      klb_auth_pkg.generate_error(p_message);
      return;
    end if;

    if l_attempts >= c_max_otp_attempts then
      bump_attempts(l_auth_id, p_lock => true);
      p_status  := '423';
      p_message := 'Too many incorrect codes. Please log in again.';
      klb_auth_pkg.generate_error(p_message);
      return;
    end if;

    if hash_code(p_code, l_auth_id) <> l_hash then
      bump_attempts(l_auth_id, p_lock => (l_attempts + 1 >= c_max_otp_attempts));
      p_status  := '403';
      p_message := 'Incorrect verification code.';
      klb_auth_pkg.generate_error(p_message);
      return;
    end if;

    -- Success: mark the row active and issue the real JWTs.
    klb_auth_pkg.mark_mfa_verified(l_auth_id);
    klb_auth_pkg.write_login_success(l_auth_id);

  exception
    when others then
      p_status  := '500';
      p_message := 'Server error: ' || sqlerrm;
      klb_auth_pkg.generate_error(p_message);
  end verify_otp;

end klb_otp_pkg;
/
