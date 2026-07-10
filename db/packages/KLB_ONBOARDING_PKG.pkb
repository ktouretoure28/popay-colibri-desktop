--------------------------------------------------------------------------------
-- Package : KLB_ONBOARDING_PKG  (body)
-- Theme   : Onboarding / "Essayer Colibri" (Colibri Desktop)
--
-- CAVEATS (validate at deployment): the Popay creation APIs may COMMIT
-- internally (partial rollback); they require an application session, opened
-- here with klb_session_pkg.set_context (admin defaults KHADIM_DEV /
-- Start Company / Popay Super User).
--------------------------------------------------------------------------------
create or replace package body klb_onboarding_pkg as

  g_resp_base    constant varchar2(64) := '[COLIBRI]';           -- = klb_auth_pkg.g_responsibility
  g_resp_admin   constant varchar2(64) := '[COLIBRI][APPADMIN]'; -- first admin
  g_comp_type    varchar2(32) := 'M';    -- TODO confirm valid comp_type
  g_lang         varchar2(8)  := 'fr';

  type t_codes is table of varchar2(32);
  g_task_codes constant t_codes := t_codes(
    'PAY_ELEMENTS','EMPLOYEES','PAY_CALENDAR','PAY_DETAILS','TAX_SOCIAL','APPROVAL');

  procedure write_status(p_status varchar2, p_message varchar2) is
  begin
    apex_json.open_object;
    apex_json.write('status', p_status);
    apex_json.write('message', p_message);
    apex_json.close_object;
  end write_status;

  function slugify(p_text varchar2) return varchar2 is
    l_s varchar2(400);
  begin
    l_s := convert(lower(p_text), 'US7ASCII');
    l_s := regexp_replace(l_s, '[^a-z0-9]+', '-');
    l_s := regexp_replace(l_s, '(^-+|-+$)', '');
    return substr(l_s, 1, 60);
  end slugify;

  function space_taken(p_identifier varchar2) return boolean is
    l_cnt pls_integer;
  begin
    select count(*) into l_cnt from klb_instance_t
     where lower(space_identifier) = lower(p_identifier);
    return l_cnt > 0;
  end space_taken;

  --------------------------------------------------------------------------
  procedure save_draft(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_token   varchar2(64);
    l_pk      number;
    l_row     klb_onboarding_draft_t%rowtype;
  begin
    p_status := '200';
    apex_json.parse(p_params);
    l_token := apex_json.get_varchar2('draft_token');

    if l_token is null then
      -- New draft
      l_row.draft_token  := lower(rawtohex(sys_guid()));
      l_row.email        := apex_json.get_varchar2('email');
      l_row.lang         := nvl(apex_json.get_varchar2('lang'), 'fr');
      l_row.current_step := nvl(apex_json.get_number('current_step'), 1);
      l_row.payload      := apex_json.get_clob('payload');
      l_row.status       := 'DRAFT';
      l_pk := klb_onboarding_draft_tapi.create_row(p_row => l_row);
      l_token := l_row.draft_token;
    else
      begin
        select draft_id into l_pk from klb_onboarding_draft_t
         where draft_token = l_token and status = 'DRAFT';
      exception
        when no_data_found then
          p_status := '404'; p_message := 'Draft not found or already submitted.';
          write_status(p_status, p_message); return;
      end;
      l_row := klb_onboarding_draft_tapi.read_row(p_draft_id => l_pk);
      l_row.email        := nvl(apex_json.get_varchar2('email'), l_row.email);
      l_row.lang         := nvl(apex_json.get_varchar2('lang'), l_row.lang);
      l_row.current_step := nvl(apex_json.get_number('current_step'), l_row.current_step);
      l_row.payload      := apex_json.get_clob('payload');
      klb_onboarding_draft_tapi.update_row(p_row => l_row);
    end if;
    commit;

    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('draft_token', l_token);
    apex_json.write('current_step', l_row.current_step);
    apex_json.write('message', 'Draft saved.');
    apex_json.close_object;
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Save draft failed: ' || sqlerrm;
      write_status(p_status, p_message);
  end save_draft;

  --------------------------------------------------------------------------
  procedure get_draft(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_lang    klb_onboarding_draft_t.lang%type;
    l_step    klb_onboarding_draft_t.current_step%type;
    l_payload clob;
  begin
    p_status := '200';
    apex_json.parse(p_params);
    select lang, current_step, payload into l_lang, l_step, l_payload
      from klb_onboarding_draft_t
     where draft_token = apex_json.get_varchar2('draft_token') and status = 'DRAFT';

    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('lang', l_lang);
    apex_json.write('current_step', l_step);
    apex_json.write('payload', nvl(l_payload, to_clob('{}')));
    apex_json.close_object;
  exception
    when no_data_found then
      p_status := '404'; p_message := 'Draft not found.';
      write_status(p_status, p_message);
    when others then
      p_status := '500'; p_message := 'Get draft failed: ' || sqlerrm;
      write_status(p_status, p_message);
  end get_draft;

  --------------------------------------------------------------------------
  procedure list_legislations(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_lang varchar2(2);
  begin
    p_status := '200';
    apex_json.parse(p_params);
    l_lang := upper(nvl(apex_json.get_varchar2('lang'), 'FR'));
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.open_array('legislations');
    -- COVERED legislations only (klb_legislation_t, active). Labels from the
    -- LEGISLATION sys_lookup for the language, fallback = klb_legislation_t.name.
    for r in (
      select kl.legislation code, nvl(v.value, kl.name) value
        from klb_legislation_t kl
        left join sys_lookup_values v
               on v.lookup_id = (select lookup_id from sys_lookups
                                  where lookup_type = 'LEGISLATION' and rownum = 1)
              and v.code = kl.legislation
              and upper(v.language) = l_lang
              and v.value_enabled = 'Y'
       where nvl(kl.active_flag, 'Y') = 'Y'
       order by kl.display_order, kl.legislation
    ) loop
      apex_json.open_object;
      apex_json.write('code', r.code);
      apex_json.write('value', r.value);
      apex_json.close_object;
    end loop;
    apex_json.close_array;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Legislations error: ' || sqlerrm;
      write_status(p_status, p_message);
  end list_legislations;

  -- Is this legislation covered (active in klb_legislation_t)?
  function legislation_covered(p_leg varchar2) return boolean is
    l_cnt pls_integer;
  begin
    select count(*) into l_cnt from klb_legislation_t
     where legislation = p_leg and nvl(active_flag, 'Y') = 'Y';
    return l_cnt > 0;
  end legislation_covered;

  --------------------------------------------------------------------------
  procedure list_salary_grids(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_legislation varchar2(32);
  begin
    p_status := '200';
    apex_json.parse(p_params);
    l_legislation := apex_json.get_varchar2('legislation');
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.open_array('grids');
    for r in (
      select tab_id, tab_name from pay_tables
       where tab_type = 'GC' and legislation = l_legislation order by tab_name
    ) loop
      apex_json.open_object;
      apex_json.write('tab_id', r.tab_id);
      apex_json.write('tab_name', r.tab_name);
      apex_json.close_object;
    end loop;
    apex_json.close_array;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Salary grids error: ' || sqlerrm;
      write_status(p_status, p_message);
  end list_salary_grids;

  --------------------------------------------------------------------------
  procedure list_plans(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_fr boolean;
  begin
    p_status := '200';
    apex_json.parse(p_params);
    l_fr := upper(nvl(apex_json.get_varchar2('lang'), 'FR')) = 'FR';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.open_array('plans');
    apex_json.open_object;
    apex_json.write('code', 'STARTER'); apex_json.write('name', 'Starter');
    apex_json.write('recommended', false); apex_json.write('price_month', 9);
    apex_json.write('tagline', case when l_fr then 'Pour démarrer votre paie' else 'Get your payroll started' end);
    apex_json.close_object;
    apex_json.open_object;
    apex_json.write('code', 'SCALEUP'); apex_json.write('name', 'Scale-up');
    apex_json.write('recommended', true); apex_json.write('price_month', 15);
    apex_json.write('tagline', case when l_fr then 'Pour les équipes qui grandissent' else 'For growing teams' end);
    apex_json.close_object;
    apex_json.close_array;
    apex_json.write('yearly_free_months', 2);
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Plans error: ' || sqlerrm;
      write_status(p_status, p_message);
  end list_plans;

  --------------------------------------------------------------------------
  procedure check_space(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_id varchar2(128);
  begin
    p_status := '200';
    apex_json.parse(p_params);
    l_id := slugify(apex_json.get_varchar2('identifier'));
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('identifier', l_id);
    apex_json.write('available', case when l_id is null then false
                                      when space_taken(l_id) then false else true end);
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Space check error: ' || sqlerrm;
      write_status(p_status, p_message);
  end check_space;

  --------------------------------------------------------------------------
  procedure seed_guided_tasks(p_instance_id number) is
    l_row   klb_onb_task_t%rowtype;
    l_id    number;
  begin
    for i in 1 .. g_task_codes.count loop
      l_row := null;
      l_row.instance_id    := p_instance_id;
      l_row.task_code      := g_task_codes(i);
      l_row.status         := 'TODO';
      l_row.current_screen := 1;
      l_id := klb_onb_task_tapi.create_row(p_row => l_row);
    end loop;
  end seed_guided_tasks;

  --------------------------------------------------------------------------
  -- Best-effort demo data so the Client Zone is not empty on a fresh instance.
  procedure seed_demo(p_instance_id number) is
    l_inv klb_invoice_t%rowtype;
    l_opt klb_option_t%rowtype;
    l_tk  klb_ticket_t%rowtype;
    l_id  number;
  begin
    l_inv := null; l_inv.instance_id := p_instance_id; l_inv.invoice_number := 'INV-0001';
    l_inv.issue_date := add_months(trunc(sysdate), -2); l_inv.due_date := add_months(trunc(sysdate), -2) + 15;
    l_inv.amount := 89; l_inv.currency := 'EUR'; l_inv.status := 'PAID';
    l_inv.period_label := to_char(add_months(sysdate, -2), 'YYYY-MM');
    l_inv.paid_date := add_months(trunc(sysdate), -2) + 10;
    l_inv.pay_method := 'CARD'; l_inv.pay_ref := 'Visa •••• 4242';
    l_id := klb_invoice_tapi.create_row(p_row => l_inv);

    -- One OVERDUE invoice (due date in the past) so the late-payment banner shows.
    l_inv := null; l_inv.instance_id := p_instance_id; l_inv.invoice_number := 'INV-0002';
    l_inv.issue_date := add_months(trunc(sysdate), -1); l_inv.due_date := trunc(sysdate) - 10;
    l_inv.amount := 89; l_inv.currency := 'EUR'; l_inv.status := 'OVERDUE';
    l_inv.period_label := to_char(add_months(sysdate, -1), 'YYYY-MM');
    l_id := klb_invoice_tapi.create_row(p_row => l_inv);

    l_inv := null; l_inv.instance_id := p_instance_id; l_inv.invoice_number := 'INV-0003';
    l_inv.issue_date := trunc(sysdate); l_inv.due_date := trunc(sysdate) + 15;
    l_inv.amount := 89; l_inv.currency := 'EUR'; l_inv.status := 'DUE';
    l_inv.period_label := to_char(sysdate, 'YYYY-MM');
    l_id := klb_invoice_tapi.create_row(p_row => l_inv);

    for c in (select column_value code, rownum rn
                from table(sys.odcivarchar2list('PRIORITY_SUPPORT', 'API_ACCESS', 'EXTRA_STORAGE'))) loop
      l_opt := null; l_opt.instance_id := p_instance_id; l_opt.option_code := c.code;
      l_opt.enabled_flag := case when c.rn = 1 then 'Y' else 'N' end;
      l_id := klb_option_tapi.create_row(p_row => l_opt);
    end loop;

    l_tk := null; l_tk.instance_id := p_instance_id;
    l_tk.subject := 'Bienvenue chez Popay Colibri'; l_tk.category := 'account';
    l_tk.priority := 'NORMAL'; l_tk.status := 'OPEN';
    l_tk.body := to_clob('Votre instance est prête. Notre équipe reste disponible.');
    l_tk.created_by := 'support@popay.com';
    l_id := klb_ticket_tapi.create_row(p_row => l_tk);
  exception
    when others then null;   -- best-effort, never blocks provisioning
  end seed_demo;

  --------------------------------------------------------------------------
  procedure log_error(p_email varchar2, p_company varchar2, p_space varchar2, p_msg varchar2, p_bt clob) is
    pragma autonomous_transaction;
    l_row   klb_provision_error_t%rowtype;
    l_id    number;
  begin
    l_row.email            := p_email;
    l_row.company_name     := p_company;
    l_row.space_identifier := p_space;
    l_row.err_msg          := p_msg;
    l_row.err_backtrace    := p_bt;
    l_id := klb_provision_error_tapi.create_row(p_row => l_row);
    commit;
  exception
    when others then rollback;
  end log_error;

  --------------------------------------------------------------------------
  procedure create_instance(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_first_name    varchar2(256);  l_last_name   varchar2(256);
    l_email         varchar2(512);  l_password    varchar2(256);
    l_phone         varchar2(64);   l_job_title   varchar2(256);
    l_company_name  varchar2(512);  l_company_desc varchar2(4000);
    l_registration  varchar2(128);  l_address     varchar2(1000);
    l_sector        varchar2(256);  l_headcount   varchar2(64);
    l_legislation   varchar2(32);   l_scal_tab_id number;
    l_auth_method   varchar2(32);   l_access_mode varchar2(32);
    l_plan_code     varchar2(32);   l_billing     varchar2(16);
    l_licences      number;         l_contract_ok varchar2(1);
    l_space         varchar2(128);  l_draft_token varchar2(64);
    l_count         pls_integer;
    l_resp_base     number;  l_resp_admin number;  l_app_id number;
    l_workspace     apex_applications.workspace%type;
    l_comp_id       number;  l_payroll_id number;  l_user_id number;
    l_user_payroll_id number;  l_instance_id number;
    l_inst          klb_instance_t%rowtype;
    l_draft_pk      number;  l_draft klb_onboarding_draft_t%rowtype;
  begin
    p_status := '201';
    apex_json.parse(p_params);
    l_first_name   := apex_json.get_varchar2('first_name');
    l_last_name    := apex_json.get_varchar2('last_name');
    l_email        := apex_json.get_varchar2('email');
    l_password     := apex_json.get_varchar2('password');
    l_phone        := apex_json.get_varchar2('phone');
    l_job_title    := apex_json.get_varchar2('job_title');
    l_company_name := apex_json.get_varchar2('company_name');
    l_company_desc := apex_json.get_varchar2('company_desc');
    l_registration := apex_json.get_varchar2('registration_no');
    l_address      := apex_json.get_varchar2('address');
    l_sector       := apex_json.get_varchar2('sector');
    l_headcount    := apex_json.get_varchar2('headcount');
    l_legislation  := apex_json.get_varchar2('legislation');
    l_scal_tab_id  := apex_json.get_number('scal_tab_id');
    l_auth_method  := nvl(apex_json.get_varchar2('auth_method'), 'PASSWORD');
    l_access_mode  := nvl(apex_json.get_varchar2('access_mode'), 'SELF');
    l_plan_code    := nvl(apex_json.get_varchar2('plan_code'), 'STARTER');
    l_billing      := nvl(apex_json.get_varchar2('billing_cycle'), 'MONTHLY');
    l_licences     := apex_json.get_number('licences');
    l_contract_ok  := nvl(apex_json.get_varchar2('contract_accepted'), 'N');
    l_space        := apex_json.get_varchar2('space_identifier');
    l_draft_token  := apex_json.get_varchar2('draft_token');

    -- 1) Validation
    if l_email is null or l_first_name is null or l_last_name is null
       or l_company_name is null or l_legislation is null then
      p_status := '400'; p_message := 'Missing required field.';
      write_status(p_status, p_message); return;
    end if;
    if l_auth_method = 'PASSWORD' and l_password is null then
      p_status := '400'; p_message := 'Password is required for the e-mail sign-in method.';
      write_status(p_status, p_message); return;
    end if;
    if l_contract_ok <> 'Y' then
      p_status := '400'; p_message := 'The contract must be accepted.';
      write_status(p_status, p_message); return;
    end if;
    -- Only covered legislations (klb_legislation_t) may subscribe.
    if not legislation_covered(l_legislation) then
      p_status := '400';
      p_message := 'Legislation not covered yet: ' || l_legislation;
      write_status(p_status, p_message); return;
    end if;

    l_space := nvl(slugify(l_space), slugify(l_company_name));

    -- One active instance per e-mail
    select count(*) into l_count from klb_instance_t
     where upper(email) = upper(l_email) and status = 'ACTIVE';
    if l_count > 0 then
      p_status := '409'; p_message := 'This e-mail already has a Colibri instance.';
      write_status(p_status, p_message); return;
    end if;
    if space_taken(l_space) then
      p_status := '409'; p_message := 'This space address is already taken.';
      write_status(p_status, p_message); return;
    end if;
    select count(*) into l_count from per_companies where upper(comp_name) = upper(l_company_name);
    if l_count = 0 then
      select count(*) into l_count from pay_payrolls
       where upper(payroll_name) = upper('Pay ' || l_company_name);
    end if;
    if l_count > 0 then
      p_status := '409'; p_message := 'This company name is already used. Please choose another.';
      write_status(p_status, p_message); return;
    end if;

    -- 2) Resolve responsibilities + APEX app/workspace
    select resp_id, app_id into l_resp_base, l_app_id
      from ppy_apex_sec_resp_t
     where upper(resp_name) = upper(g_resp_base) and nvl(active_flag,'Y')='Y' and rownum = 1;
    select resp_id into l_resp_admin
      from ppy_apex_sec_resp_t
     where upper(resp_name) = upper(g_resp_admin) and nvl(active_flag,'Y')='Y' and rownum = 1;
    select workspace into l_workspace
      from apex_applications where application_id = l_app_id and rownum = 1;

    -- Admin application session for the Popay creation APIs.
    klb_session_pkg.set_context;   -- KHADIM_DEV / Start Company / Popay Super User

    -- 3) Company. Assign the comp_id explicitly from PER_COMPANIES_SEQ instead
    --    of letting PER_COMPANIES_API do max(comp_id)+1 (which races under
    --    concurrency and can violate PER_COMP_PK).
    select per_companies_seq.nextval into l_comp_id from dual;
    per_companies_api.create_company(
        p_comp_name => l_company_name, p_comp_type => g_comp_type, p_comp_id => l_comp_id
      , p_comp_address => l_address, p_comp_postal_box => null, p_comp_telephone => l_phone
      , p_comp_fax => null, p_comp_email => l_email, p_sigle => null
      , p_business_line => l_sector, p_sec_social_number => null, p_ninea => l_registration
      , p_code_contribuable => null, p_legislation => l_legislation
      , p_caisse_payeur => null, p_leave_profil_id => null);

    per_company_apps_api.create_company_app(
        p_company_app_id => null, p_comp_id => l_comp_id, p_app_id => l_app_id
      , p_app_name => g_resp_base, p_date_from => sysdate
      , p_date_till => add_months(sysdate, 12*30), p_default_user_resp_id => l_resp_base
      , p_default_lang => g_lang, p_create_by => l_email, p_creation_date => sysdate
      , p_last_update_by => null, p_last_update_date => null);

    -- 4) Payroll (created by create_company) + salary grid
    select payroll_id into l_payroll_id from (
      select payroll_id from pay_payrolls where comp_id = l_comp_id order by payroll_id)
     where rownum = 1;
    if l_scal_tab_id is not null then
      update pay_payrolls set scale_tab_id = l_scal_tab_id, use_scale = 'Y'
       where payroll_id = l_payroll_id;   -- Popay payroll table (not a klb_ table)
    end if;

    -- 5) APEX user + Popay password
    l_user_id := ppy_apex_sec_users_api.create_user(
        p_login => l_email, p_prenom => l_first_name, p_nom => l_last_name
      , p_description => l_company_name, p_email => l_email
      , p_web_password => nvl(l_password, lower(rawtohex(sys_guid())))
      , p_workspace => l_workspace, p_account_expiry => null, p_account_locked => 'N'
      , p_change_password_on_first_use => 'N', p_dev_priv => null, p_send_notif => 'N');
    if l_auth_method = 'PASSWORD' then
      per_sec_group_profils_pkg.manage_passwd(
          p_user_name => l_email, p_opeation => 'CHANGE', p_passwd => l_password
        , p_email => l_email, p_application_id => l_app_id, p_comp_id => l_comp_id
        , p_change_password_on_first_use => 'N');
    end if;

    -- 6) Payroll authorisation + grant base [COLIBRI] and [COLIBRI][APPADMIN]
    l_user_payroll_id := per_sec_group_profils_pkg.add_payroll_authorisation(
        p_user_id => l_user_id, p_payroll_id => l_payroll_id, p_start_date => trunc(sysdate));
    per_sec_group_profils_pkg.add_resp_authorisation(
        p_user_id => l_user_id, p_resp_id => l_resp_base
      , p_user_payroll_id => l_user_payroll_id, p_auto_attribution_flag => 'Y'
      , p_start_date => trunc(sysdate));
    per_sec_group_profils_pkg.add_resp_authorisation(
        p_user_id => l_user_id, p_resp_id => l_resp_admin
      , p_user_payroll_id => l_user_payroll_id, p_auto_attribution_flag => 'Y'
      , p_start_date => trunc(sysdate));

    -- 7) Instance record (via TAPI) — no user/payroll/resp columns
    l_inst.space_identifier  := l_space;
    l_inst.comp_id           := l_comp_id;
    l_inst.first_name        := l_first_name;
    l_inst.last_name         := l_last_name;
    l_inst.email             := l_email;
    l_inst.phone             := l_phone;
    l_inst.job_title         := l_job_title;
    l_inst.company_name      := l_company_name;
    l_inst.company_desc      := l_company_desc;
    l_inst.registration_no   := l_registration;
    l_inst.address           := l_address;
    l_inst.sector            := l_sector;
    l_inst.headcount         := l_headcount;
    l_inst.legislation       := l_legislation;
    l_inst.scal_tab_id       := l_scal_tab_id;
    l_inst.auth_method       := l_auth_method;
    l_inst.access_mode       := l_access_mode;
    l_inst.plan_code         := l_plan_code;
    l_inst.billing_cycle     := l_billing;
    l_inst.licences          := l_licences;
    l_inst.contract_accepted := 'Y';
    l_inst.status            := 'ACTIVE';
    l_inst.creation_date     := trunc(sysdate);   -- explicit: the TAPI would insert NULL
    l_instance_id := klb_instance_tapi.create_row(p_row => l_inst);

    -- 8) Guided tasks + demo Client Zone data
    seed_guided_tasks(l_instance_id);
    seed_demo(l_instance_id);

    -- 9) Mark draft submitted
    if l_draft_token is not null then
      begin
        select draft_id into l_draft_pk from klb_onboarding_draft_t where draft_token = l_draft_token;
        l_draft := klb_onboarding_draft_tapi.read_row(p_draft_id => l_draft_pk);
        l_draft.status := 'SUBMITTED';
        l_draft.instance_id := l_instance_id;
        klb_onboarding_draft_tapi.update_row(p_row => l_draft);
      exception when no_data_found then null; end;
    end if;

    commit;

    apex_json.open_object;
    apex_json.write('status', '201');
    apex_json.write('instance_id', l_instance_id);
    apex_json.write('space_identifier', l_space);
    apex_json.write('space_url', 'https://' || l_space || '.colibri.popay.hr');
    apex_json.write('auth_method', l_auth_method);
    apex_json.write('comp_id', l_comp_id);
    apex_json.write('message', 'Instance created.');
    apex_json.close_object;
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Instance creation failed: ' || sqlerrm;
      log_error(l_email, l_company_name, l_space, p_message,
                to_clob(dbms_utility.format_error_backtrace));
      write_status(p_status, p_message);
  end create_instance;

end klb_onboarding_pkg;
/
