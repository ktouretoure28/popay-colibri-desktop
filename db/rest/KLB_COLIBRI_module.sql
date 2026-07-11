--------------------------------------------------------------------------------
-- Module ORDS : KLB_COLIBRI_DESKTOP
-- Theme        : REST API Colibri Desktop
-- Base path    : /klb_colibri/
-- Endpoints:
--    POST /klb_colibri/auth/token     -> login (email + password)              [dedicated]
--    POST /klb_colibri/auth/otp       -> verify 2FA OTP (Bearer <mfa_token>)   [dedicated]
--    POST /klb_colibri/auth/refresh   -> refresh JWT (Bearer <refresh_token>)  [dedicated]
--    POST /klb_colibri/public         -> PUBLIC dispatcher  (no control)       {procedure,params}
--    POST /klb_colibri/execute        -> SECURED dispatcher (Bearer JWT)       {procedure,params}
--
-- Handlers only route; all logic lives in the klb_ packages.
--------------------------------------------------------------------------------
begin
  ords.enable_schema(
      p_enabled             => true,
      p_schema              => 'BRUTUS_PROD',
      p_url_mapping_type    => 'BASE_PATH',
      p_url_mapping_pattern => 'brutus_prod',
      p_auto_rest_auth      => false);

  ords.define_module(
      p_module_name    => 'KLB_COLIBRI_DESKTOP',
      p_base_path      => '/klb_colibri/',
      p_items_per_page => 25,
      p_status         => 'PUBLISHED',
      p_comments       => 'Colibri Desktop - REST API');

  --------------------------------------------------------------------------
  -- POST auth/token -> login
  --------------------------------------------------------------------------
  ords.define_template(p_module_name => 'KLB_COLIBRI_DESKTOP', p_pattern => 'auth/token',
      p_priority => 0, p_etag_type => 'HASH', p_comments => 'Login - obtain the JWT');
  ords.define_handler(
      p_module_name => 'KLB_COLIBRI_DESKTOP', p_pattern => 'auth/token', p_method => 'POST',
      p_source_type => 'plsql/block', p_mimes_allowed => 'application/json',
      p_source =>
'declare
  l_email varchar2(4000); l_password varchar2(4000); l_force boolean;
  l_auth_id number; l_status varchar2(40); l_message varchar2(4000);
begin
  apex_json.parse(:body_text);
  l_email    := apex_json.get_varchar2(p_path => ''email'');
  l_password := apex_json.get_varchar2(p_path => ''password'');
  l_force    := nvl(apex_json.get_boolean(p_path => ''force_2fa''), false);
  if l_email is null or l_password is null then
    klb_auth_pkg.generate_error(p_err_msg => ''E-mail and password are required.'');
    :status_code := 400; return;
  end if;
  klb_auth_pkg.authentifier(p_email => l_email, p_password => l_password,
    p_auth_id => l_auth_id, p_status => l_status, p_message => l_message, p_force_2fa => l_force);
  :status_code := nvl(l_status, ''200'');
exception when others then klb_auth_pkg.generate_error(sqlerrm); :status_code := 500;
end;');

  --------------------------------------------------------------------------
  -- POST auth/otp -> verify 2FA (Bearer <mfa_token>)
  --------------------------------------------------------------------------
  ords.define_template(p_module_name => 'KLB_COLIBRI_DESKTOP', p_pattern => 'auth/otp',
      p_priority => 0, p_etag_type => 'HASH', p_comments => '2FA - verify OTP then issue JWT');
  ords.define_handler(
      p_module_name => 'KLB_COLIBRI_DESKTOP', p_pattern => 'auth/otp', p_method => 'POST',
      p_source_type => 'plsql/block', p_mimes_allowed => 'application/json',
      p_source =>
'declare
  l_status varchar2(40); l_message varchar2(4000);
begin
  apex_json.parse(:body_text);
  klb_otp_pkg.verify_otp(p_code => apex_json.get_varchar2(p_path => ''code''),
    p_status => l_status, p_message => l_message);
  :status_code := nvl(l_status, ''200'');
exception when others then klb_auth_pkg.generate_error(sqlerrm); :status_code := 500;
end;');
  ords.define_parameter(p_module_name => 'KLB_COLIBRI_DESKTOP', p_pattern => 'auth/otp',
      p_method => 'POST', p_name => 'Authorization', p_bind_variable_name => 'Authorization',
      p_source_type => 'HEADER', p_param_type => 'STRING', p_access_method => 'IN', p_comments => NULL);

  --------------------------------------------------------------------------
  -- POST auth/refresh -> refresh (Bearer <refresh_token>)
  --------------------------------------------------------------------------
  ords.define_template(p_module_name => 'KLB_COLIBRI_DESKTOP', p_pattern => 'auth/refresh',
      p_priority => 0, p_etag_type => 'HASH', p_comments => 'Refresh the JWT');
  ords.define_handler(
      p_module_name => 'KLB_COLIBRI_DESKTOP', p_pattern => 'auth/refresh', p_method => 'POST',
      p_source_type => 'plsql/block', p_mimes_allowed => 'application/json',
      p_source =>
'declare
  l_status varchar2(40); l_message varchar2(4000);
begin
  klb_jwt_pkg.rafraichir_token(p_status => l_status, p_message => l_message);
  :status_code := nvl(l_status, ''200'');
exception when others then klb_auth_pkg.generate_error(sqlerrm); :status_code := 401;
end;');
  ords.define_parameter(p_module_name => 'KLB_COLIBRI_DESKTOP', p_pattern => 'auth/refresh',
      p_method => 'POST', p_name => 'Authorization', p_bind_variable_name => 'Authorization',
      p_source_type => 'HEADER', p_param_type => 'STRING', p_access_method => 'IN', p_comments => NULL);

  --------------------------------------------------------------------------
  -- POST public -> PUBLIC dispatcher (no control)   { procedure, params }
  --------------------------------------------------------------------------
  ords.define_template(p_module_name => 'KLB_COLIBRI_DESKTOP', p_pattern => 'public',
      p_priority => 0, p_etag_type => 'HASH',
      p_comments => 'Public dispatcher - generic APIs (subscription, LOV, password reset)');
  ords.define_handler(
      p_module_name => 'KLB_COLIBRI_DESKTOP', p_pattern => 'public', p_method => 'POST',
      p_source_type => 'plsql/block', p_mimes_allowed => 'application/json',
      p_source =>
'declare
  l_body clob := :body_text;
  l_procedure varchar2(100); l_params clob;
  l_status varchar2(40); l_message varchar2(4000);
begin
  l_procedure := json_value(l_body, ''$.procedure'');
  l_params    := json_query(l_body, ''$.params'' returning clob);
  klb_public_dispatch_pkg.handle_request(p_procedure => l_procedure, p_params => l_params,
    p_status => l_status, p_message => l_message);
  :status_code := nvl(l_status, ''200'');
exception when others then klb_auth_pkg.generate_error(sqlerrm); :status_code := 500;
end;');

  --------------------------------------------------------------------------
  -- POST execute -> SECURED dispatcher (Bearer JWT)  { procedure, params }
  --------------------------------------------------------------------------
  ords.define_template(p_module_name => 'KLB_COLIBRI_DESKTOP', p_pattern => 'execute',
      p_priority => 0, p_etag_type => 'HASH',
      p_comments => 'Secured dispatcher - routes {procedure,params} (JWT + responsibility + session)');
  ords.define_handler(
      p_module_name => 'KLB_COLIBRI_DESKTOP', p_pattern => 'execute', p_method => 'POST',
      p_source_type => 'plsql/block', p_mimes_allowed => 'application/json',
      p_source =>
'declare
  l_body clob := :body_text;
  l_procedure varchar2(100); l_params clob;
  l_status varchar2(40); l_message varchar2(4000);
begin
  l_procedure := json_value(l_body, ''$.procedure'');
  l_params    := json_query(l_body, ''$.params'' returning clob);
  klb_dispatch_pkg.handle_request(p_procedure => l_procedure, p_params => l_params,
    p_status => l_status, p_message => l_message);
  :status_code := nvl(l_status, ''200'');
exception when others then klb_auth_pkg.generate_error(sqlerrm); :status_code := 500;
end;');
  ords.define_parameter(p_module_name => 'KLB_COLIBRI_DESKTOP', p_pattern => 'execute',
      p_method => 'POST', p_name => 'Authorization', p_bind_variable_name => 'Authorization',
      p_source_type => 'HEADER', p_param_type => 'STRING', p_access_method => 'IN', p_comments => NULL);

  --------------------------------------------------------------------------
  -- POST auth/sso -> SSO initiation (contract). Live SSO requires an external
  -- IdP (Microsoft Entra / Google Workspace / SAML). Returns 501 + the provider
  -- catalogue so the UI can reflect real state until the IdP is configured.
  --------------------------------------------------------------------------
  ords.define_template(p_module_name => 'KLB_COLIBRI_DESKTOP', p_pattern => 'auth/sso',
      p_priority => 0, p_etag_type => 'HASH', p_comments => 'SSO initiation (contract, 501 until IdP configured)');
  ords.define_handler(
      p_module_name => 'KLB_COLIBRI_DESKTOP', p_pattern => 'auth/sso', p_method => 'POST',
      p_source_type => 'plsql/block', p_mimes_allowed => 'application/json',
      p_source =>
'begin
  apex_json.open_object;
  apex_json.write(''status'', ''501'');
  apex_json.write(''message'', ''SSO not configured yet (external IdP required).'');
  apex_json.open_array(''providers'');
  apex_json.open_object; apex_json.write(''code'', ''ms'');     apex_json.write(''name'', ''Microsoft Entra ID''); apex_json.write(''enabled'', false); apex_json.close_object;
  apex_json.open_object; apex_json.write(''code'', ''google''); apex_json.write(''name'', ''Google Workspace'');   apex_json.write(''enabled'', false); apex_json.close_object;
  apex_json.open_object; apex_json.write(''code'', ''saml'');   apex_json.write(''name'', ''SAML 2.0'');            apex_json.write(''enabled'', false); apex_json.close_object;
  apex_json.close_array;
  apex_json.close_object;
  :status_code := 501;
exception when others then klb_auth_pkg.generate_error(sqlerrm); :status_code := 500;
end;');

  commit;
end;
/
