--------------------------------------------------------------------------------
-- Package : KLB_PWD_PKG  (specification)
-- Theme   : Password reset with verification (Colibri Desktop) — PUBLIC
-- Role    : "Forgot password" flow, routed by the PUBLIC dispatcher (no JWT,
--           no user session):
--             PWD_RESET_REQUEST { email }         -> stores a hashed code, returns reset_token
--             PWD_RESET_VERIFY  { reset_token, code, new_password }
--                                                 -> verifies, then changes the password
--           The verification code is NEVER stored in clear. The password change
--           itself needs a privileged Popay context, so reset_verify opens the
--           admin session internally (like provisioning). Uniform dispatcher
--           signature (p_params clob, p_status out, p_message out).
--------------------------------------------------------------------------------
create or replace package klb_pwd_pkg as
  procedure reset_request(p_params clob, p_status out varchar2, p_message out varchar2);
  procedure reset_verify (p_params clob, p_status out varchar2, p_message out varchar2);
end klb_pwd_pkg;
/
