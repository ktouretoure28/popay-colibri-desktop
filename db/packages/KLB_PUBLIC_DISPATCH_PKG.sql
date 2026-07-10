--------------------------------------------------------------------------------
-- Package : KLB_PUBLIC_DISPATCH_PKG  (PUBLIC dispatcher)
-- Theme   : Generic / public API dispatcher (Colibri Desktop)
-- Role    : Entry point behind POST /klb_colibri/public. NO authentication, NO
--           user session. Serves the "generic" APIs (subscription/onboarding,
--           reference lists, password reset). It only routes procedures declared
--           dispatcher='PUBLIC' & active in KLB_API_REGISTRY_T (defense in depth).
--           Provisioning procedures (create_instance, password change) open the
--           ADMIN Popay session themselves when they must call privileged APIs.
--           Every theme procedure shares (p_params clob, p_status out, p_message out).
--------------------------------------------------------------------------------
create or replace package klb_public_dispatch_pkg as
  procedure handle_request(
    p_procedure   varchar2
  , p_params      clob
  , p_status      out varchar2
  , p_message     out varchar2
  );
end klb_public_dispatch_pkg;
/
create or replace package body klb_public_dispatch_pkg as

  procedure write_error(p_status varchar2, p_message varchar2) is
  begin
    apex_json.open_object;
    apex_json.write('status', p_status);
    apex_json.write('message', p_message);
    apex_json.close_object;
  end write_error;

  procedure route(
    p_procedure   varchar2
  , p_params      clob
  , p_status      out varchar2
  , p_message     out varchar2
  ) is
  begin
    case upper(p_procedure)
      -- Onboarding (generic)
      when 'ONB_LEGISLATIONS'   then klb_onboarding_pkg.list_legislations(p_params, p_status, p_message);
      when 'ONB_GRIDS'          then klb_onboarding_pkg.list_salary_grids(p_params, p_status, p_message);
      when 'ONB_PLANS'          then klb_onboarding_pkg.list_plans(p_params, p_status, p_message);
      when 'ONB_SPACE_CHECK'    then klb_onboarding_pkg.check_space(p_params, p_status, p_message);
      when 'ONB_SAVE_DRAFT'     then klb_onboarding_pkg.save_draft(p_params, p_status, p_message);
      when 'ONB_GET_DRAFT'      then klb_onboarding_pkg.get_draft(p_params, p_status, p_message);
      when 'ONB_CREATE_INSTANCE'then klb_onboarding_pkg.create_instance(p_params, p_status, p_message);
      -- Password reset (generic, with verification)
      when 'PWD_RESET_REQUEST'  then klb_pwd_pkg.reset_request(p_params, p_status, p_message);
      when 'PWD_RESET_VERIFY'   then klb_pwd_pkg.reset_verify(p_params, p_status, p_message);
      else
        p_status := '404';
        p_message := 'Unknown procedure: ' || p_procedure;
        write_error(p_status, p_message);
    end case;
  end route;

  procedure handle_request(
    p_procedure   varchar2
  , p_params      clob
  , p_status      out varchar2
  , p_message     out varchar2
  ) is
    l_dispatcher klb_api_registry_t.dispatcher%type;
    l_active     klb_api_registry_t.active_flag%type;
  begin
    if p_procedure is null then
      p_status := '400'; p_message := 'Missing procedure.';
      write_error(p_status, p_message); return;
    end if;

    -- Only procedures declared PUBLIC & active may run here (defense in depth).
    begin
      select dispatcher, active_flag into l_dispatcher, l_active
        from klb_api_registry_t where procedure_name = upper(p_procedure);
    exception
      when no_data_found then
        p_status := '404'; p_message := 'Unknown procedure: ' || p_procedure;
        write_error(p_status, p_message); return;
    end;
    if nvl(l_active, 'N') <> 'Y' or l_dispatcher <> 'PUBLIC' then
      p_status := '404'; p_message := 'Procedure not available on this endpoint: ' || p_procedure;
      write_error(p_status, p_message); return;
    end if;

    route(p_procedure, p_params, p_status, p_message);
  exception
    when others then
      p_status := '500'; p_message := 'Server error: ' || sqlerrm;
      write_error(p_status, p_message);
  end handle_request;

end klb_public_dispatch_pkg;
/
