--------------------------------------------------------------------------------
-- Package : KLB_DISPATCH_PKG  (SECURED dispatcher)
-- Theme   : Authenticated API dispatcher (Colibri Desktop)
-- Role    : Single authenticated entry point behind POST /klb_colibri/execute.
--           Mechanism (per KLB_API_REGISTRY_T, dispatcher='SECURED'):
--             1. resolve the procedure in the registry (else 404); it must be a
--                SECURED procedure (else 404 — public ones use /public);
--             2. validate the Bearer JWT -> auth_id (else 401);
--             3. authorisation: if allowed_resps is set, the connected user must
--                hold one of those responsibilities on his company (else 403);
--             4. initialise the Popay session with the base [COLIBRI]
--                responsibility — a FAILURE here raises 500 (task not run);
--             5. route {procedure, params} to the theme procedure.
--           Every theme procedure shares (p_params clob, p_status out, p_message out).
--------------------------------------------------------------------------------
create or replace package klb_dispatch_pkg as
  procedure handle_request(
    p_procedure   varchar2
  , p_params      clob
  , p_status      out varchar2
  , p_message     out varchar2
  );
end klb_dispatch_pkg;
/
create or replace package body klb_dispatch_pkg as

  procedure write_error(p_status varchar2, p_message varchar2) is
  begin
    apex_json.open_object;
    apex_json.write('status', p_status);
    apex_json.write('message', p_message);
    apex_json.close_object;
  end write_error;

  -- Does the connected user hold any of the CSV responsibilities on his company?
  function user_has_any_resp(
    p_user_id   number
  , p_comp_id   number
  , p_allowed   varchar2
  ) return boolean is
    l_cnt   pls_integer;
  begin
    select count(*) into l_cnt
      from ppy_apex_sec_user_resp_t     ur
      join ppy_apex_sec_resp_t          rr on rr.resp_id = ur.resp_id
      join ppy_apex_sec_user_payrolls_v up on up.user_payroll_id = ur.user_payroll_id
      join pay_payrolls                 pp on pp.payroll_id = up.payroll_id
     where ur.user_id = p_user_id
       and pp.comp_id = p_comp_id
       and nvl(ur.active_flag, 'Y') = 'Y'
       and instr(',' || p_allowed || ',', ',' || rr.resp_name || ',') > 0;
    return l_cnt > 0;
  end user_has_any_resp;

  -- Restore the connected user's Popay session context (base [COLIBRI]).
  procedure set_user_context(p_auth_id number) is
    l_user_name  klb_authentication_t.user_name%type;
    l_comp_name  klb_authentication_t.comp_name%type;
  begin
    select user_name, comp_name into l_user_name, l_comp_name
      from klb_authentication_t where auth_id = p_auth_id;
    klb_session_pkg.set_context(
      p_user_name => l_user_name
    , p_comp_name => l_comp_name
    , p_resp_name => klb_auth_pkg.g_responsibility);
  end set_user_context;

  procedure route(
    p_procedure   varchar2
  , p_params      clob
  , p_status      out varchar2
  , p_message     out varchar2
  ) is
  begin
    case upper(p_procedure)
      when 'PING' then
        p_status := '200';
        apex_json.open_object;
        apex_json.write('status', '200');
        apex_json.write('message', 'pong');
        apex_json.close_object;

      -- Onboarding guided tasks
      when 'ONB_TASK_LIST'   then klb_onb_task_pkg.list_tasks(p_params, p_status, p_message);
      when 'ONB_TASK_GET'    then klb_onb_task_pkg.get_task(p_params, p_status, p_message);
      when 'ONB_TASK_SAVE'   then klb_onb_task_pkg.save_task(p_params, p_status, p_message);

      -- Multi-company (user-level: company-agnostic)
      when 'CZ_MY_COMPANIES'       then klb_clientzone_pkg.get_my_companies(p_params, p_status, p_message);
      when 'CZ_SET_DEFAULT_COMPANY'then klb_clientzone_pkg.set_default_company(p_params, p_status, p_message);
      when 'CZ_POPAY_CONTACTS'     then klb_clientzone_pkg.get_popay_contacts(p_params, p_status, p_message);

      -- Client Zone core / mixed
      when 'CZ_SESSION'      then klb_clientzone_pkg.get_session(p_params, p_status, p_message);
      when 'CZ_OVERVIEW'     then klb_clientzone_pkg.get_overview(p_params, p_status, p_message);
      when 'CZ_COMPANY_GET'  then klb_clientzone_pkg.get_company(p_params, p_status, p_message);
      when 'CZ_COMPANY_SAVE' then klb_clientzone_pkg.save_company(p_params, p_status, p_message);
      when 'CZ_PLAN_GET'     then klb_clientzone_pkg.get_plan(p_params, p_status, p_message);
      when 'CZ_PLAN_CHANGE'  then klb_clientzone_pkg.change_plan(p_params, p_status, p_message);
      when 'CZ_OPTION_LIST'  then klb_clientzone_pkg.list_options(p_params, p_status, p_message);
      when 'CZ_OPTION_TOGGLE'then klb_clientzone_pkg.toggle_option(p_params, p_status, p_message);
      when 'CZ_CONTRACT_GET' then klb_clientzone_pkg.get_contract(p_params, p_status, p_message);
      when 'CZ_DATA_EXPORT'  then klb_clientzone_pkg.request_data_export(p_params, p_status, p_message);
      when 'CZ_DATA_DELETE'  then klb_clientzone_pkg.request_data_delete(p_params, p_status, p_message);
      -- Invoices
      when 'CZ_INVOICE_LIST' then klb_billing_pkg.list_invoices(p_params, p_status, p_message);
      when 'CZ_INVOICE_GET'  then klb_billing_pkg.get_invoice(p_params, p_status, p_message);
      when 'CZ_INVOICE_PDF'  then klb_billing_pkg.get_invoice_pdf(p_params, p_status, p_message);
      when 'CZ_INVOICE_PAY'  then klb_billing_pkg.pay_invoice(p_params, p_status, p_message);
      -- Administrators
      when 'CZ_ADMIN_LIST'   then klb_admin_pkg.list_admins(p_params, p_status, p_message);
      when 'CZ_ADMIN_INVITE' then klb_admin_pkg.invite_admin(p_params, p_status, p_message);
      when 'CZ_ADMIN_ROLES'  then klb_admin_pkg.set_roles(p_params, p_status, p_message);
      when 'CZ_ADMIN_REVOKE' then klb_admin_pkg.revoke_admin(p_params, p_status, p_message);
      -- Tickets
      when 'CZ_TICKET_LIST'  then klb_ticket_pkg.list_tickets(p_params, p_status, p_message);
      when 'CZ_TICKET_GET'   then klb_ticket_pkg.get_ticket(p_params, p_status, p_message);
      when 'CZ_TICKET_CREATE'then klb_ticket_pkg.create_ticket(p_params, p_status, p_message);
      -- Settings / contacts (config)
      when 'CZ_SETTINGS_GET' then klb_cz_config_pkg.get_settings(p_params, p_status, p_message);
      when 'CZ_SETTINGS_SAVE'then klb_cz_config_pkg.save_settings(p_params, p_status, p_message);
      when 'CZ_CONTACT_LIST' then klb_cz_config_pkg.list_contacts(p_params, p_status, p_message);
      when 'CZ_CONTACT_SAVE' then klb_cz_config_pkg.save_contact(p_params, p_status, p_message);
      when 'CZ_LOGO_GET'     then klb_cz_config_pkg.get_logo(p_params, p_status, p_message);
      when 'CZ_LOGO_SAVE'    then klb_cz_config_pkg.save_logo(p_params, p_status, p_message);
      when 'CZ_MYTHEME_SET'  then klb_cz_config_pkg.set_my_theme(p_params, p_status, p_message);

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
    l_auth_id    number;
    l_user_id    number;
    l_user_name  klb_authentication_t.user_name%type;
    l_dispatcher klb_api_registry_t.dispatcher%type;
    l_allowed    klb_api_registry_t.allowed_resps%type;
    l_active     klb_api_registry_t.active_flag%type;   -- registry active flag
    l_req_comp   number;                                -- requested company (_comp_id)
    l_active_cmp number;                                -- resolved ACTIVE company
    l_ctx_cmp    number;                                -- company used for the session context
    l_agnostic   boolean;                               -- company-agnostic procedure?
  begin
    -- 0) Procedure required
    if p_procedure is null then
      p_status := '400'; p_message := 'Missing procedure.';
      write_error(p_status, p_message); return;
    end if;

    -- 1) Registry: must exist, be active, and be a SECURED procedure
    begin
      select dispatcher, allowed_resps, active_flag
        into l_dispatcher, l_allowed, l_active
        from klb_api_registry_t
       where procedure_name = upper(p_procedure);
    exception
      when no_data_found then
        p_status := '404'; p_message := 'Unknown procedure: ' || p_procedure;
        write_error(p_status, p_message); return;
    end;
    if nvl(l_active, 'N') <> 'Y' or l_dispatcher <> 'SECURED' then
      p_status := '404'; p_message := 'Procedure not available on this endpoint: ' || p_procedure;
      write_error(p_status, p_message); return;
    end if;

    -- 2) Authentication (Bearer JWT)
    if klb_jwt_pkg.valider_token(p_auth_id => l_auth_id, p_token_type => 'TOKEN') <> 1 then
      p_status := '401'; p_message := 'Invalid or expired token.';
      return;   -- valider_token already wrote the error JSON
    end if;

    -- 3) Identity of the connected user (the token proves the PERSON, not a company)
    select user_id, user_name into l_user_id, l_user_name
      from klb_authentication_t where auth_id = l_auth_id;

    -- Requested ACTIVE company: the BFF injects a reserved "_comp_id" key.
    l_req_comp := null;
    if p_params is not null then
      begin
        apex_json.parse(p_params);
        l_req_comp := apex_json.get_number('_comp_id');
      exception when others then l_req_comp := null;
      end;
    end if;

    l_agnostic   := upper(p_procedure) in ('CZ_MY_COMPANIES', 'CZ_SET_DEFAULT_COMPANY');

    -- An EXPLICIT company request that the user is not authorised on is rejected
    -- (never silently falls back to the default — the switcher must stay honest).
    if l_req_comp is not null
       and not klb_clientzone_pkg.has_colibri(l_user_id, l_req_comp) then
      p_status := '403'; p_message := 'You have no access to the requested company.';
      write_error(p_status, p_message); return;
    end if;

    l_active_cmp := klb_clientzone_pkg.resolve_active_company(l_user_id, l_req_comp);

    if l_agnostic then
      -- User-level calls: establish identity on ANY authorised company.
      l_ctx_cmp := nvl(l_active_cmp, klb_clientzone_pkg.first_company(l_user_id));
      if l_ctx_cmp is null then
        p_status := '403'; p_message := 'No Colibri access for this account.';
        write_error(p_status, p_message); return;
      end if;
    else
      -- Company-scoped calls need a resolved active company.
      if l_active_cmp is null then
        p_status := '409'; p_message := 'Company selection required.';
        write_error(p_status, p_message); return;
      end if;
      -- Authorisation: the required responsibility must be held ON that company.
      if l_allowed is not null
         and not user_has_any_resp(l_user_id, l_active_cmp, l_allowed) then
        p_status := '403'; p_message := 'Your role does not grant access to this API.';
        write_error(p_status, p_message); return;
      end if;
      l_ctx_cmp := l_active_cmp;
    end if;

    -- 4) Session initialisation on the active company — failure is a hard error.
    begin
      klb_session_pkg.set_context_by_comp_id(
        p_user_name => l_user_name
      , p_comp_id   => l_ctx_cmp
      , p_resp_name => klb_auth_pkg.g_responsibility);
    exception
      when others then
        p_status := '500';
        p_message := 'Session initialization failed: ' || sqlerrm;
        write_error(p_status, p_message); return;
    end;

    -- 5) Route
    route(p_procedure, p_params, p_status, p_message);

  exception
    when others then
      p_status := '500'; p_message := 'Server error: ' || sqlerrm;
      write_error(p_status, p_message);
  end handle_request;

end klb_dispatch_pkg;
/
