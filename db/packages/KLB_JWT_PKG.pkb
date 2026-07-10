--------------------------------------------------------------------------------
-- Package : KLB_JWT_PKG  (body)
-- Theme   : JSON Web Tokens (Colibri Desktop)
--------------------------------------------------------------------------------
create or replace package body klb_jwt_pkg as

  -- !!! Externalise (wallet / secured parameter table) before production.
  g_jwt_secret_key          varchar2(4000) := 'klb#ColibriDesktop#2026~{JWT}|secret#change-me';
  g_token_time_out          number := 500;   -- access token  : minutes
  g_refresh_token_time_out  number := 20;    -- refresh token  : hours
  g_mfa_token_time_out      number := 10;    -- MFA challenge  : minutes

  --------------------------------------------------------------------------
  function token_timeout_sec return number is
  begin
    return g_token_time_out * 60;
  end token_timeout_sec;

  --------------------------------------------------------------------------
  function generer_token(
    p_auth_id      number
  , p_token_type   varchar2 default 'TOKEN'
  ) return varchar2 is
    l_exp_sec   number;
  begin
    case upper(p_token_type)
      when 'VALIDATE' then l_exp_sec := 60 * 60 * g_refresh_token_time_out;
      when 'MFA'      then l_exp_sec := 60 * g_mfa_token_time_out;
      else                 l_exp_sec := 60 * g_token_time_out;
    end case;

    return apex_jwt.encode(
             p_iss           => 'POPAY_KLB_COLIBRI_DESKTOP',
             p_sub           => p_auth_id,
             p_iat_ts        => sysdate,
             p_exp_sec       => l_exp_sec,
             p_other_claims  => '"token_type": ' || apex_json.stringify(upper(p_token_type)),
             p_signature_key => sys.utl_raw.cast_to_raw(g_jwt_secret_key)
           );
  end generer_token;

  --------------------------------------------------------------------------
  function decode_token(
    p_token_str    in  varchar2
  , p_token_type   in  varchar2
  , p_auth_id      out number
  ) return number is
    v_token       apex_jwt.t_token;
    v_token_str   varchar2(4000);
    v_token_type  varchar2(4000);
  begin
    if p_token_str is null then
      apex_json.open_object;
      apex_json.write('message', 'Missing or invalid token');
      apex_json.close_object;
      return -1;
    end if;

    -- Strip the "Bearer " prefix if present.
    v_token_str := regexp_replace(p_token_str, '^Bearer ', '');

    v_token := apex_jwt.decode(
                 p_value         => v_token_str,
                 p_signature_key => sys.utl_raw.cast_to_raw(g_jwt_secret_key));

    apex_json.parse(v_token.payload);
    p_auth_id    := to_number(apex_json.get_varchar2('sub'));
    v_token_type := apex_json.get_varchar2('token_type');

    -- The token type must match the expected use.
    if nvl(v_token_type, 'F') <> upper(nvl(p_token_type, 'G')) then
      apex_json.open_object;
      apex_json.write('message', 'Invalid token type');
      apex_json.close_object;
      return -1;
    end if;

    -- Raises if the token is expired / badly signed.
    apex_jwt.validate(p_token => v_token);

    return 1;
  exception
    when others then
      apex_json.open_object;
      apex_json.write('message',  'Token invalid');
      apex_json.write('error',    sqlerrm);
      apex_json.close_object;
      return -1;
  end decode_token;

  --------------------------------------------------------------------------
  function valider_token(
    p_auth_id      out number
  , p_token_type   in  varchar2 default 'TOKEN'
  ) return number is
    l_token_str   varchar2(4000);
  begin
    l_token_str := owa_util.get_cgi_env('Authorization');

    -- Decode + verify signature/type/expiry (writes error JSON on failure).
    if decode_token(l_token_str, p_token_type, p_auth_id) <> 1 then
      return -1;
    end if;

    -- The authentication record must still be valid (active session).
    if klb_auth_pkg.is_auth_valid(p_auth_id) <> 1 then
      apex_json.open_object;
      apex_json.write('message', 'Invalid session');
      apex_json.close_object;
      return -1;
    end if;

    return 1;
  exception
    when others then
      apex_json.open_object;
      apex_json.write('message',  'Token invalid');
      apex_json.write('error',    sqlerrm);
      apex_json.close_object;
      return -1;
  end valider_token;

  --------------------------------------------------------------------------
  procedure rafraichir_token(
    p_status   out varchar2
  , p_message  out varchar2
  ) is
    l_token     varchar2(4000);
    l_auth_id   number;
  begin
    p_status := '200';

    if valider_token(p_auth_id => l_auth_id, p_token_type => 'VALIDATE') <> 1 then
      p_status  := '401';
      p_message := 'Invalid refresh token.';
      return;
    end if;

    l_token := generer_token(p_auth_id => l_auth_id, p_token_type => 'TOKEN');

    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('token', l_token);
    apex_json.write('expires_in', token_timeout_sec);
    apex_json.write('message', 'Token refreshed successfully');
    apex_json.close_object;
  exception
    when others then
      p_status  := '401';
      p_message := 'Error => ' || sqlerrm;
      apex_json.open_object;
      apex_json.write('status', '401');
      apex_json.write('message', p_message);
      apex_json.close_object;
  end rafraichir_token;

end klb_jwt_pkg;
/
