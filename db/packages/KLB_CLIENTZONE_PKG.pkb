--------------------------------------------------------------------------------
-- Package : KLB_CLIENTZONE_PKG  (body)
-- Theme   : Client Zone - core & mixed sections (Colibri Desktop)
--------------------------------------------------------------------------------
create or replace package body klb_clientzone_pkg as

  procedure write_status(p_status varchar2, p_message varchar2) is
  begin
    apex_json.open_object;
    apex_json.write('status', p_status);
    apex_json.write('message', p_message);
    apex_json.close_object;
  end write_status;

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
  begin
    if l_instance is null then
      p_status := '404'; p_message := 'No instance for the connected account.';
      write_status(p_status, p_message); return;
    end if;
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('instance_id', l_instance);
    apex_json.write('email', klb_session_pkg.g_ctx_user_name);
    apex_json.write('company', klb_session_pkg.g_ctx_comp_name);
    apex_json.open_array('roles');
    -- Roles = the sub-responsibilities [COLIBRI][XXX] the user holds.
    for r in (
      select distinct lower(regexp_replace(rr.resp_name, '^\[COLIBRI\]\[(.+)\]$', '\1')) role_code
        from ppy_apex_sec_user_resp_t ur
        join ppy_apex_sec_resp_t      rr on rr.resp_id = ur.resp_id
       where ur.user_id = klb_session_pkg.g_ctx_user_id
         and nvl(ur.active_flag, 'Y') = 'Y'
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

end klb_clientzone_pkg;
/
