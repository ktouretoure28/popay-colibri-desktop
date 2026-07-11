--------------------------------------------------------------------------------
-- Package : KLB_CLIENTZONE_PKG  (body)
-- Theme   : Client Zone - core & mixed sections (Colibri Desktop)
--------------------------------------------------------------------------------
create or replace package body klb_clientzone_pkg as

  c_base    constant varchar2(32) := '[COLIBRI]';           -- base responsibility
  c_pref    constant varchar2(32) := 'KLB_DEFAULT_COMPANY'; -- default-company preference

  procedure write_status(p_status varchar2, p_message varchar2) is
  begin
    apex_json.open_object;
    apex_json.write('status', p_status);
    apex_json.write('message', p_message);
    apex_json.close_object;
  end write_status;

  -- ── Multi-company helpers ──────────────────────────────────────────────
  function has_colibri(p_user_id number, p_comp_id number) return boolean is
    l_cnt pls_integer;
  begin
    select count(*) into l_cnt
      from ppy_apex_sec_user_resp_t     ur
      join ppy_apex_sec_resp_t          rr on rr.resp_id = ur.resp_id
      join ppy_apex_sec_user_payrolls_v up on up.user_payroll_id = ur.user_payroll_id
      join pay_payrolls                 pp on pp.payroll_id = up.payroll_id
     where ur.user_id = p_user_id
       and pp.comp_id = p_comp_id
       and rr.resp_name = c_base
       and nvl(ur.active_flag, 'Y') = 'Y'
       and nvl(up.active_flag, 'Y') = 'Y';
    return l_cnt > 0;
  end has_colibri;

  function company_count(p_user_id number) return number is
    l_n number;
  begin
    select count(distinct pp.comp_id) into l_n
      from ppy_apex_sec_user_resp_t     ur
      join ppy_apex_sec_resp_t          rr on rr.resp_id = ur.resp_id
      join ppy_apex_sec_user_payrolls_v up on up.user_payroll_id = ur.user_payroll_id
      join pay_payrolls                 pp on pp.payroll_id = up.payroll_id
     where ur.user_id = p_user_id
       and rr.resp_name = c_base
       and nvl(ur.active_flag, 'Y') = 'Y'
       and nvl(up.active_flag, 'Y') = 'Y';
    return l_n;
  end company_count;

  function first_company(p_user_id number) return number is
    l_id number;
  begin
    select min(pp.comp_id) into l_id
      from ppy_apex_sec_user_resp_t     ur
      join ppy_apex_sec_resp_t          rr on rr.resp_id = ur.resp_id
      join ppy_apex_sec_user_payrolls_v up on up.user_payroll_id = ur.user_payroll_id
      join pay_payrolls                 pp on pp.payroll_id = up.payroll_id
     where ur.user_id = p_user_id
       and rr.resp_name = c_base
       and nvl(ur.active_flag, 'Y') = 'Y'
       and nvl(up.active_flag, 'Y') = 'Y';
    return l_id;
  end first_company;

  -- User's default company from the Popay preference (null if unset/unreadable).
  function default_company(p_user_id number) return number is
    l_id number;
  begin
    l_id := a0_preferences_pkg.get_active_prefs_number(
              p_pref_code   => c_pref
            , p_comp_id     => null
            , p_user_id     => p_user_id
            , p_emp_id      => null
            , p_legislation => null);
    return l_id;
  exception
    when others then return null;
  end default_company;

  function resolve_active_company(p_user_id number, p_req_comp_id number) return number is
    l_def number;
  begin
    -- 1) explicit request (must be authorised)
    if p_req_comp_id is not null and has_colibri(p_user_id, p_req_comp_id) then
      return p_req_comp_id;
    end if;
    -- 2) stored default (must still be authorised)
    l_def := default_company(p_user_id);
    if l_def is not null and has_colibri(p_user_id, l_def) then
      return l_def;
    end if;
    -- 3) single company -> transparent
    if company_count(p_user_id) = 1 then
      return first_company(p_user_id);
    end if;
    -- 4) ambiguous -> caller must ask the user to choose
    return null;
  end resolve_active_company;

  --------------------------------------------------------------------------
  function current_instance_id return number is
    l_id number;
  begin
    select instance_id into l_id
      from klb_instance_t
     where comp_id = klb_session_pkg.g_ctx_comp_id
       and status = 'ACTIVE'
       and rownum = 1;
    return l_id;
  exception
    when no_data_found then return null;
  end current_instance_id;

  --------------------------------------------------------------------------
  procedure get_session(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := current_instance_id;
    l_accent   varchar2(32);
    l_font     varchar2(32);
    l_textsize varchar2(32);
  begin
    if l_instance is null then
      p_status := '404'; p_message := 'No instance for the connected account.';
      write_status(p_status, p_message); return;
    end if;
    -- Personalisation (accent / font / text size) so the whole client zone can
    -- theme itself for every user of the company, not just appadmin.
    begin
      select json_value(payload, '$.accent'),
             json_value(payload, '$.font'),
             json_value(payload, '$.textsize')
        into l_accent, l_font, l_textsize
        from klb_setting_t where instance_id = l_instance;
    exception when no_data_found then l_accent := null; end;
    -- User-level override (KLB_USER_THEME preference) WINS over the company
    -- settings, per key.
    declare
      l_ujson varchar2(4000);
    begin
      l_ujson := a0_preferences_pkg.get_active_prefs_varchar(
                   p_pref_code   => 'KLB_USER_THEME'
                 , p_comp_id     => null
                 , p_user_id     => klb_session_pkg.g_ctx_user_id
                 , p_emp_id      => null
                 , p_legislation => null);
      if l_ujson is not null then
        l_accent   := nvl(json_value(l_ujson, '$.accent'),   l_accent);
        l_font     := nvl(json_value(l_ujson, '$.font'),     l_font);
        l_textsize := nvl(json_value(l_ujson, '$.textsize'), l_textsize);
      end if;
    exception when others then null; end;
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('instance_id', l_instance);
    apex_json.write('email', klb_session_pkg.g_ctx_user_name);
    apex_json.write('company', klb_session_pkg.g_ctx_comp_name);
    apex_json.write('comp_id', klb_session_pkg.g_ctx_comp_id);
    apex_json.write('companies_count', company_count(klb_session_pkg.g_ctx_user_id));
    if l_accent is not null then apex_json.write('accent', l_accent); end if;
    if l_font is not null then apex_json.write('font', l_font); end if;
    if l_textsize is not null then apex_json.write('textsize', l_textsize); end if;
    apex_json.open_array('roles');
    -- Roles = the sub-responsibilities [COLIBRI][XXX] the user holds
    -- ON THE ACTIVE COMPANY (scoped by payroll -> comp_id).
    for r in (
      select distinct lower(regexp_replace(rr.resp_name, '^\[COLIBRI\]\[(.+)\]$', '\1')) role_code
        from ppy_apex_sec_user_resp_t     ur
        join ppy_apex_sec_resp_t          rr on rr.resp_id = ur.resp_id
        join ppy_apex_sec_user_payrolls_v up on up.user_payroll_id = ur.user_payroll_id
        join pay_payrolls                 pp on pp.payroll_id = up.payroll_id
       where ur.user_id = klb_session_pkg.g_ctx_user_id
         and pp.comp_id = klb_session_pkg.g_ctx_comp_id
         and nvl(ur.active_flag, 'Y') = 'Y'
         and nvl(up.active_flag, 'Y') = 'Y'
         and rr.resp_name like '[COLIBRI][%'
       order by 1
    ) loop
      apex_json.write(r.role_code);
    end loop;
    apex_json.close_array;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Session error: ' || sqlerrm;
      write_status(p_status, p_message);
  end get_session;

  --------------------------------------------------------------------------
  procedure get_overview(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := current_instance_id;
    l_plan     klb_instance_t.plan_code%type;
    l_licences klb_instance_t.licences%type;
    l_st       klb_instance_t.status%type;
    l_amt      number;  l_due date;
    l_open_tk  pls_integer;  l_opt pls_integer;
  begin
    if l_instance is null then
      p_status := '404'; p_message := 'No instance for the connected account.';
      write_status(p_status, p_message); return;
    end if;
    select plan_code, licences, status into l_plan, l_licences, l_st
      from klb_instance_t where instance_id = l_instance;
    begin
      select amount, due_date into l_amt, l_due from (
        select amount, due_date from klb_invoice_t
         where instance_id = l_instance and status in ('DUE','OVERDUE') order by due_date)
       where rownum = 1;
    exception when no_data_found then l_amt := null; l_due := null; end;
    select count(*) into l_open_tk from klb_ticket_t where instance_id = l_instance and status <> 'CLOSED';
    select count(*) into l_opt from klb_option_t where instance_id = l_instance and enabled_flag = 'Y';

    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.open_object('tiles');
    apex_json.write('account_status', l_st);
    apex_json.open_object('next_invoice');
    apex_json.write('amount', l_amt);
    apex_json.write('due_date', to_char(l_due, 'YYYY-MM-DD'));
    apex_json.close_object;
    apex_json.write('plan', l_plan);
    apex_json.write('licences', l_licences);
    apex_json.write('active_modules', l_opt);
    apex_json.write('open_tickets', l_open_tk);
    apex_json.close_object;
    apex_json.open_array('recent_tickets');
    for r in (select ticket_id, subject, status, to_char(creation_date,'YYYY-MM-DD') dt
                from (select * from klb_ticket_t where instance_id = l_instance
                       order by creation_date desc) where rownum <= 5) loop
      apex_json.open_object;
      apex_json.write('ticket_id', r.ticket_id);
      apex_json.write('subject', r.subject);
      apex_json.write('status', r.status);
      apex_json.write('date', r.dt);
      apex_json.close_object;
    end loop;
    apex_json.close_array;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Overview error: ' || sqlerrm;
      write_status(p_status, p_message);
  end get_overview;

  --------------------------------------------------------------------------
  procedure get_company(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := current_instance_id;
  begin
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    for r in (
      select i.company_name, i.legislation, i.sector, i.headcount, i.address,
             i.registration_no, i.phone, c.comp_email
        from klb_instance_t i
        left join per_companies c on c.comp_id = i.comp_id
       where i.instance_id = l_instance
    ) loop
      apex_json.write('company_name', r.company_name);
      apex_json.write('legislation', r.legislation);
      apex_json.write('sector', r.sector);
      apex_json.write('headcount', r.headcount);
      apex_json.write('address', r.address);
      apex_json.write('registration_no', r.registration_no);
      apex_json.write('phone', r.phone);
      apex_json.write('email', r.comp_email);
    end loop;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Company error: ' || sqlerrm;
      write_status(p_status, p_message);
  end get_company;

  --------------------------------------------------------------------------
  procedure save_company(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := current_instance_id;
    l_row      klb_instance_t%rowtype;
  begin
    apex_json.parse(p_params);
    l_row := klb_instance_tapi.read_row(p_instance_id => l_instance);
    l_row.sector          := nvl(apex_json.get_varchar2('sector'), l_row.sector);
    l_row.headcount       := nvl(apex_json.get_varchar2('headcount'), l_row.headcount);
    l_row.address         := nvl(apex_json.get_varchar2('address'), l_row.address);
    l_row.registration_no := nvl(apex_json.get_varchar2('registration_no'), l_row.registration_no);
    l_row.phone           := nvl(apex_json.get_varchar2('phone'), l_row.phone);
    klb_instance_tapi.update_row(p_row => l_row);
    commit;
    p_status := '200';
    write_status('200', 'Company updated.');
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Company save error: ' || sqlerrm;
      write_status(p_status, p_message);
  end save_company;

  --------------------------------------------------------------------------
  procedure get_plan(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := current_instance_id;
  begin
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    for r in (select plan_code, billing_cycle, licences from klb_instance_t
               where instance_id = l_instance) loop
      apex_json.write('plan_code', r.plan_code);
      apex_json.write('billing_cycle', r.billing_cycle);
      apex_json.write('licences', r.licences);
    end loop;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Plan error: ' || sqlerrm;
      write_status(p_status, p_message);
  end get_plan;

  --------------------------------------------------------------------------
  procedure change_plan(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := current_instance_id;
    l_row      klb_instance_t%rowtype;
  begin
    apex_json.parse(p_params);
    l_row := klb_instance_tapi.read_row(p_instance_id => l_instance);
    l_row.plan_code     := nvl(apex_json.get_varchar2('plan_code'), l_row.plan_code);
    l_row.billing_cycle := nvl(apex_json.get_varchar2('billing_cycle'), l_row.billing_cycle);
    l_row.licences      := nvl(apex_json.get_number('licences'), l_row.licences);
    klb_instance_tapi.update_row(p_row => l_row);
    commit;
    p_status := '200';
    write_status('200', 'Plan updated.');
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Plan change error: ' || sqlerrm;
      write_status(p_status, p_message);
  end change_plan;

  --------------------------------------------------------------------------
  -- Modules & account options catalogue for the connected company:
  --   * price = KLB_MODULE_LEG_T.price for the company's legislation when it
  --     exists, else the module default price;
  --   * a module excluded for the company's legislation is NOT returned;
  --   * enabled = core module (always on) or an enabled klb_option_t row.
  --------------------------------------------------------------------------
  procedure list_options(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := current_instance_id;
    l_leg      klb_instance_t.legislation%type;

    procedure write_group(p_array varchar2, p_type varchar2) is
    begin
      apex_json.open_array(p_array);
      for r in (
        select m.module_code, m.name, m.description, m.icon, m.core_flag, m.features,
               nvl(ml.price, m.price) price,
               (select max(o.enabled_flag) from klb_option_t o
                 where o.instance_id = l_instance and o.option_code = m.module_code) enabled_flag
          from klb_module_t m
          left join klb_module_leg_t ml
                 on ml.module_id = m.module_id and ml.legislation = l_leg
         where m.module_type = p_type
           and nvl(m.active_flag, 'Y') = 'Y'
           and nvl(ml.excluded_flag, 'N') <> 'Y'      -- legislation exclusion
         order by m.display_order, m.module_code
      ) loop
        apex_json.open_object;
        apex_json.write('module_code', r.module_code);
        apex_json.write('name', r.name);
        apex_json.write('description', r.description);
        apex_json.write('icon', r.icon);
        apex_json.write('core', r.core_flag = 'Y');
        apex_json.write('price', r.price);
        apex_json.write('enabled', r.core_flag = 'Y' or nvl(r.enabled_flag, 'N') = 'Y');
        -- "Inclut par défaut" chips ('|'-separated in klb_module_t.features)
        apex_json.open_array('features');
        if r.features is not null then
          declare
            l_f apex_t_varchar2 := apex_string.split(r.features, '|');
          begin
            for i in 1 .. l_f.count loop
              apex_json.write(l_f(i));
            end loop;
          end;
        end if;
        apex_json.close_array;
        apex_json.close_object;
      end loop;
      apex_json.close_array;
    end write_group;
  begin
    if l_instance is null then
      p_status := '404'; p_message := 'No instance for the connected account.';
      write_status(p_status, p_message); return;
    end if;
    select legislation into l_leg from klb_instance_t where instance_id = l_instance;

    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('legislation', l_leg);
    write_group('modules', 'MODULE');
    write_group('options', 'OPTION');
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Options error: ' || sqlerrm;
      write_status(p_status, p_message);
  end list_options;

  --------------------------------------------------------------------------
  procedure toggle_option(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := current_instance_id;
    l_code     varchar2(32);
    l_enable   varchar2(1);
    l_pk       number;
    l_row      klb_option_t%rowtype;
  begin
    apex_json.parse(p_params);
    l_code   := apex_json.get_varchar2('option_code');
    l_enable := case when apex_json.get_boolean('enabled') then 'Y' else 'N' end;
    if l_code is null then
      p_status := '400'; p_message := 'option_code is required.';
      write_status(p_status, p_message); return;
    end if;
    -- Core modules are included in the plan and cannot be toggled.
    declare
      l_core pls_integer;
    begin
      select count(*) into l_core from klb_module_t
       where module_code = l_code and core_flag = 'Y';
      if l_core > 0 then
        p_status := '400'; p_message := 'This module is included in your plan.';
        write_status(p_status, p_message); return;
      end if;
    end;

    begin
      select option_id into l_pk from klb_option_t
       where instance_id = l_instance and option_code = l_code;
      l_row := klb_option_tapi.read_row(p_option_id => l_pk);
      l_row.enabled_flag := l_enable;
      klb_option_tapi.update_row(p_row => l_row);
    exception
      when no_data_found then
        l_row := null;
        l_row.instance_id  := l_instance;
        l_row.option_code  := l_code;
        l_row.enabled_flag := l_enable;
        l_pk := klb_option_tapi.create_row(p_row => l_row);
    end;
    commit;
    p_status := '200';
    write_status('200', 'Option updated.');
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Option toggle error: ' || sqlerrm;
      write_status(p_status, p_message);
  end toggle_option;

  --------------------------------------------------------------------------
  procedure get_contract(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := current_instance_id;
  begin
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    for r in (select contract_accepted, plan_code, billing_cycle, licences,
                     to_char(nvl(creation_date, trunc(sysdate)),'YYYY-MM-DD') start_dt,
                     to_char(add_months(nvl(creation_date, trunc(sysdate)),12),'YYYY-MM-DD') renew_dt
                from klb_instance_t where instance_id = l_instance) loop
      apex_json.write('accepted', r.contract_accepted = 'Y');
      apex_json.write('plan_code', r.plan_code);
      apex_json.write('billing_cycle', r.billing_cycle);
      apex_json.write('licences', r.licences);
      apex_json.write('start_date', r.start_dt);
      apex_json.write('renewal_date', r.renew_dt);
      apex_json.write('notice', '60 jours avant renouvellement');
    end loop;
    apex_json.open_array('documents');
    for d in (select 'SERVICE_CONTRACT' c from dual
              union all select 'GDPR_DPA' from dual
              union all select 'PAYROLL_MANDATE' from dual) loop
      apex_json.open_object; apex_json.write('code', d.c); apex_json.close_object;
    end loop;
    apex_json.close_array;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Contract error: ' || sqlerrm;
      write_status(p_status, p_message);
  end get_contract;

  --------------------------------------------------------------------------
  procedure request_data_export(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := current_instance_id;
    l_row      klb_data_request_t%rowtype;
    l_id       number;
  begin
    l_row.instance_id  := l_instance;
    l_row.request_type := 'EXPORT';
    l_row.status       := 'PENDING';
    l_row.requested_by := klb_session_pkg.g_ctx_user_name;
    l_id := klb_data_request_tapi.create_row(p_row => l_row);
    commit;
    p_status := '201';
    apex_json.open_object;
    apex_json.write('status', '201');
    apex_json.write('data_request_id', l_id);
    apex_json.write('message', 'Data export requested. You will be notified when it is ready.');
    apex_json.close_object;
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Export request error: ' || sqlerrm;
      write_status(p_status, p_message);
  end request_data_export;

  --------------------------------------------------------------------------
  procedure request_data_delete(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := current_instance_id;
    l_row      klb_data_request_t%rowtype;
    l_id       number;
  begin
    apex_json.parse(p_params);
    if not nvl(apex_json.get_boolean('confirm'), false) then
      p_status := '400'; p_message := 'Deletion must be explicitly confirmed (confirm=true).';
      write_status(p_status, p_message); return;
    end if;
    l_row.instance_id  := l_instance;
    l_row.request_type := 'DELETE';
    l_row.status       := 'PENDING';
    l_row.reason       := apex_json.get_varchar2('reason');
    l_row.requested_by := klb_session_pkg.g_ctx_user_name;
    l_id := klb_data_request_tapi.create_row(p_row => l_row);
    commit;
    p_status := '201';
    apex_json.open_object;
    apex_json.write('status', '201');
    apex_json.write('data_request_id', l_id);
    apex_json.write('message', 'Deletion requested. Our team will process it after a grace period.');
    apex_json.close_object;
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Delete request error: ' || sqlerrm;
      write_status(p_status, p_message);
  end request_data_delete;

  --------------------------------------------------------------------------
  -- Companies the connected user may operate on, with the roles held on each
  -- and the current default. Works WITHOUT an active company (user-level).
  --------------------------------------------------------------------------
  procedure get_my_companies(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_user number := klb_session_pkg.g_ctx_user_id;
    l_def  number := default_company(l_user);
  begin
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('count', company_count(l_user));
    if l_def is not null then apex_json.write('default_comp_id', l_def); end if;
    apex_json.write('active_comp_id', resolve_active_company(l_user, null));
    -- User's default language (from the KLB_USER_THEME preference) so the app can
    -- switch to it right after login.
    declare
      l_uj varchar2(4000); l_lang varchar2(16);
    begin
      l_uj := a0_preferences_pkg.get_active_prefs_varchar(
                p_pref_code => 'KLB_USER_THEME', p_comp_id => null, p_user_id => l_user,
                p_emp_id => null, p_legislation => null);
      if l_uj is not null then l_lang := json_value(l_uj, '$.lang'); end if;
      if l_lang is not null then apex_json.write('lang', l_lang); end if;
    exception when others then null; end;
    apex_json.open_array('companies');
    for c in (
      select pp.comp_id, max(cc.comp_name) comp_name
        from ppy_apex_sec_user_resp_t     ur
        join ppy_apex_sec_resp_t          rr on rr.resp_id = ur.resp_id
        join ppy_apex_sec_user_payrolls_v up on up.user_payroll_id = ur.user_payroll_id
        join pay_payrolls                 pp on pp.payroll_id = up.payroll_id
        join per_companies                cc on cc.comp_id = pp.comp_id
       where ur.user_id = l_user
         and rr.resp_name = c_base
         and nvl(ur.active_flag, 'Y') = 'Y'
         and nvl(up.active_flag, 'Y') = 'Y'
       group by pp.comp_id
       order by max(cc.comp_name)
    ) loop
      apex_json.open_object;
      apex_json.write('comp_id', c.comp_id);
      apex_json.write('comp_name', c.comp_name);
      apex_json.write('is_default', l_def = c.comp_id);
      apex_json.open_array('roles');
      for r in (
        select distinct lower(regexp_replace(rr.resp_name, '^\[COLIBRI\]\[(.+)\]$', '\1')) role_code
          from ppy_apex_sec_user_resp_t     ur
          join ppy_apex_sec_resp_t          rr on rr.resp_id = ur.resp_id
          join ppy_apex_sec_user_payrolls_v up on up.user_payroll_id = ur.user_payroll_id
          join pay_payrolls                 pp on pp.payroll_id = up.payroll_id
         where ur.user_id = l_user
           and pp.comp_id = c.comp_id
           and nvl(ur.active_flag, 'Y') = 'Y'
           and nvl(up.active_flag, 'Y') = 'Y'
           and rr.resp_name like '[COLIBRI][%'
         order by 1
      ) loop
        apex_json.write(r.role_code);
      end loop;
      apex_json.close_array;
      apex_json.close_object;
    end loop;
    apex_json.close_array;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Companies error: ' || sqlerrm;
      write_status(p_status, p_message);
  end get_my_companies;

  --------------------------------------------------------------------------
  -- Persist the user's default company (preference KLB_DEFAULT_COMPANY).
  -- Used by the first choice AND by the sidebar switcher.
  --------------------------------------------------------------------------
  procedure set_default_company(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_user number := klb_session_pkg.g_ctx_user_id;
    l_comp number;
    l_pk   number;
  begin
    apex_json.parse(p_params);
    l_comp := apex_json.get_number('comp_id');
    if l_comp is null then
      p_status := '400'; p_message := 'comp_id is required.';
      write_status(p_status, p_message); return;
    end if;
    if not has_colibri(l_user, l_comp) then
      p_status := '403'; p_message := 'You have no access to this company.';
      write_status(p_status, p_message); return;
    end if;
    a0_preferences_pkg.set_preference(
      p_pref_code   => c_pref
    , p_comp_id     => null
    , p_user_id     => l_user
    , p_emp_id      => null
    , p_legislation => null
    , p_prefs_value => to_char(l_comp));
    commit;
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('default_comp_id', l_comp);
    apex_json.close_object;
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Set default company error: ' || sqlerrm;
      write_status(p_status, p_message);
  end set_default_company;

  --------------------------------------------------------------------------
  -- Popay contacts for the connected company's legislation (fallback DEFAULT).
  --------------------------------------------------------------------------
  procedure get_popay_contacts(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := current_instance_id;
    l_leg      klb_instance_t.legislation%type;
    l_use_leg  varchar2(32);
    l_cnt      pls_integer;
  begin
    if l_instance is null then
      p_status := '404'; p_message := 'No instance for the connected account.';
      write_status(p_status, p_message); return;
    end if;
    select legislation into l_leg from klb_instance_t where instance_id = l_instance;
    -- Use the legislation rows if any, else fall back to DEFAULT.
    select count(*) into l_cnt from klb_popay_contact_t
     where legislation = l_leg and nvl(active_flag, 'Y') = 'Y';
    l_use_leg := case when l_cnt > 0 then l_leg else 'DEFAULT' end;

    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('legislation', l_leg);
    apex_json.open_array('contacts');
    for c in (
      select contact_type, role_label, name, email, phone, action_label, action_icon,
             initials, accent, icon
        from klb_popay_contact_t
       where legislation = l_use_leg and nvl(active_flag, 'Y') = 'Y'
       order by display_order, contact_type
    ) loop
      apex_json.open_object;
      apex_json.write('contact_type', c.contact_type);
      apex_json.write('role_label', c.role_label);
      apex_json.write('name', c.name);
      apex_json.write('email', c.email);
      apex_json.write('phone', c.phone);
      apex_json.write('action_label', c.action_label);
      apex_json.write('action_icon', c.action_icon);
      if c.initials is not null then apex_json.write('initials', c.initials); end if;
      if c.accent is not null then apex_json.write('accent', c.accent); end if;
      if c.icon is not null then apex_json.write('icon', c.icon); end if;
      apex_json.close_object;
    end loop;
    apex_json.close_array;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Popay contacts error: ' || sqlerrm;
      write_status(p_status, p_message);
  end get_popay_contacts;

end klb_clientzone_pkg;
/
