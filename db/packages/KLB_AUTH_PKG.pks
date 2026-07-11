--------------------------------------------------------------------------------
-- Package : KLB_AUTH_PKG  (specification)
-- Theme   : Authentication / Login (Colibri Desktop)
-- Role    : Login orchestration. Mirrors CLBRI_AUTH_PKG (inspired by
--           PER_TM_MA_CLOCKING_INTERFACE_PKG.init_user_session). Validation:
--             - the user exists in WWV_FLOW_USERS and the password is valid
--             - the user holds the g_responsibility ('Colibri') and we resolve
--               his company (1 record expected, else the first)
--           Then: lockout (5 attempts), 2FA branching (see KLB_OTP_PKG),
--           JWT generation, trace in KLB_AUTHENTICATION_T.
--------------------------------------------------------------------------------
create or replace package klb_auth_pkg as

  -- Base responsibility required to access the app (package variable).
  -- Role sub-responsibilities ([COLIBRI][APPADMIN] ...) are authorisation
  -- markers checked by the secured dispatcher; the session is always
  -- initialised with this base responsibility.
  g_responsibility   varchar2(256) := '[COLIBRI]';

  -- Lockout parameters.
  c_max_attempts     constant pls_integer := 5;   -- failures before lockout
  c_lock_window_min  constant pls_integer := 15;  -- sliding window (minutes)

  -- Writes a generic JSON error response to the output stream.
  procedure generate_error(
    p_err_msg   varchar2
  );

  -- 1 if the authentication record is still valid (status OK).
  function is_auth_valid(
    p_auth_id   number
  ) return number;

  -- Writes the final success JSON envelope (JWT + user block) for an auth row.
  -- Shared by the password flow and the OTP flow (KLB_OTP_PKG).
  procedure write_login_success(
    p_auth_id   number
  );

  -- Marks an auth row as fully authenticated (status OK, mfa VERIFIED).
  -- Called at the end of the non-2FA path, and by KLB_OTP_PKG after the OTP
  -- has been verified. Autonomous transaction.
  procedure mark_mfa_verified(
    p_auth_id   number
  );

  -- Login: validates the user, handles lockout, branches to 2FA when enabled,
  -- else generates the JWT. Writes the JSON response (success or error) to the
  -- output stream.
  --   p_status : 200 (ok) / 401 (credentials) / 403 (no Colibri resp)
  --              / 423 (locked) / 500
  --   When 2FA is enabled the response carries { otp_required:true, mfa_token }
  --   and the JWT is issued only after KLB_OTP_PKG.verify_otp.
  procedure authentifier(
    p_email     varchar2
  , p_password  varchar2
  , p_auth_id   out number
  , p_status    out varchar2
  , p_message   out varchar2
  , p_force_2fa boolean default false   -- DEV: force the OTP challenge on demand
  );

end klb_auth_pkg;
/
