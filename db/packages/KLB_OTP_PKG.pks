--------------------------------------------------------------------------------
-- Package : KLB_OTP_PKG  (specification)
-- Theme   : Two-factor authentication / one-time password (Colibri Desktop)
-- Role    : Second factor for the login flow. After the password is validated
--           (KLB_AUTH_PKG), if 2FA is enabled for the account we:
--             1. generate a 6-digit OTP, store only its SHA-256 hash + expiry
--                on the KLB_AUTHENTICATION_T row and set mfa_state='PENDING_OTP';
--             2. return an { otp_required:true, mfa_token } response instead of
--                the JWT (the mfa_token is a very short-lived 'MFA' JWT bound to
--                the auth_id);
--             3. on POST auth/otp, verify the code against the hash (max tries),
--                and only then issue the real access/refresh JWTs.
--           The OTP is NEVER stored or logged in clear text. Delivery (e-mail /
--           SMS) is a TODO hook (g_deliver): in DEV the code is written to
--           dbms_output and, when g_expose_dev_otp is true, echoed in the
--           response for testing.
--------------------------------------------------------------------------------
create or replace package klb_otp_pkg as

  -- Is 2FA enabled for this account? Phase 2 ships a company/user policy hook;
  -- defaults to g_default_mfa_enabled until wired to a real setting.
  function is_mfa_enabled(
    p_user_id   number
  , p_comp_id   number
  ) return boolean;

  -- Generates + stores an OTP for an auth row and writes the JSON challenge
  -- response { status:200, otp_required:true, mfa_token, expires_in }.
  procedure start_challenge(
    p_auth_id   number
  );

  -- Verifies the code for the auth row carried by the MFA token (Authorization
  -- header). On success issues the final JWTs (delegates to
  -- KLB_AUTH_PKG.write_login_success). Writes the JSON response.
  --   p_status : 200 (ok) / 400 (missing) / 401 (bad/expired MFA token)
  --              / 403 (wrong code) / 423 (too many wrong codes) / 500
  procedure verify_otp(
    p_code      varchar2
  , p_status    out varchar2
  , p_message   out varchar2
  );

end klb_otp_pkg;
/
