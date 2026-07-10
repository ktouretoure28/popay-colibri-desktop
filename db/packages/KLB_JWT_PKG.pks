--------------------------------------------------------------------------------
-- Package : KLB_JWT_PKG  (specification)
-- Theme   : JSON Web Tokens (Colibri Desktop)
-- Role    : Generation / validation / refresh of JWTs. Mirrors CLBRI_JWT_PKG
--           (itself based on INT_RDS_JWT_API). The "sub" claim = auth_id
--           (cf. KLB_AUTHENTICATION_T).
--------------------------------------------------------------------------------
create or replace package klb_jwt_pkg as

  -- Generate a signed JWT (HMAC). p_token_type:
  --   'TOKEN'    -> access token  (short lived)
  --   'VALIDATE' -> refresh token (long lived)
  --   'MFA'      -> 2FA challenge token (very short lived, cf. KLB_OTP_PKG)
  function generer_token(
    p_auth_id      number
  , p_token_type   varchar2 default 'TOKEN'
  ) return varchar2;

  -- Validate the JWT in the Authorization: Bearer xxx header.
  -- Returns 1 if valid, -1 otherwise. Exposes the auth_id (sub claim).
  -- Also enforces that the backing auth record is still active (status OK).
  function valider_token(
    p_auth_id      out number
  , p_token_type   in  varchar2 default 'TOKEN'
  ) return number;

  -- Decode + verify signature/type/expiry of a token STRING (not the header)
  -- WITHOUT the active-session (status OK) check. Used for the MFA challenge
  -- token, whose auth record is still in the 'MFA' state.
  -- Returns 1 if valid, -1 otherwise. Exposes the auth_id (sub claim).
  function decode_token(
    p_token_str    in  varchar2
  , p_token_type   in  varchar2
  , p_auth_id      out number
  ) return number;

  -- Refresh the access token from a refresh token.
  -- Writes the JSON response ({ token, message }) to the output stream.
  procedure rafraichir_token(
    p_status   out varchar2
  , p_message  out varchar2
  );

  -- Access-token lifetime, in seconds (for the expires_in field).
  function token_timeout_sec return number;

end klb_jwt_pkg;
/
