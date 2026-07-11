--------------------------------------------------------------------------------
-- Package : KLB_ADMIN_PKG
-- Theme   : Client Zone - Administrators & access (Colibri Desktop)
-- Role    : Reached via the SECURED dispatcher ([COLIBRI][APPADMIN]). Roles ARE
--           Popay responsibilities [COLIBRI][*]; this package grants/revokes them.
--             CZ_ADMIN_LIST   -> users + their [COLIBRI][*] roles (read)
--             CZ_ADMIN_INVITE -> create the user if needed + grant base + roles
--             CZ_ADMIN_ROLES  -> set the exact roles (grant missing, remove others)
--             CZ_ADMIN_REVOKE -> remove all [COLIBRI]% responsibilities (this company)
--
--           IMPORTANT: creating users / granting responsibilities needs a
--           privileged Popay context, opened with klb_session_pkg.set_context
--           (admin defaults). That call RESETS klb_session_pkg.g_ctx_comp_id, so
--           the connected company is captured FIRST and threaded explicitly —
--           otherwise grants would land on the admin company (comp 0).
--------------------------------------------------------------------------------
create or replace package klb_admin_pkg as
  procedure list_admins (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure invite_admin(p_params clob, p_status out varchar2, p_message out varchar2);
  procedure set_roles   (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure revoke_admin(p_params clob, p_status out varchar2, p_message out varchar2);
end klb_admin_pkg;
/
create or replace package body klb_admin_pkg as

  g_resp_base constant varchar2(64) := '[COLIBRI]';

  procedure write_status(p_status varchar2, p_message varchar2) is
  begin
    apex_json.open_object; apex_json.write('status', p_status);
    apex_json.write('message', p_message); apex_json.close_object;
  end write_status;

  function user_id_by_email(p_email varchar2) return number is
    l_id number;
  begin
    select user_id into l_id from wwv_flow_users
     where upper(user_name) = upper(p_email) and rownum = 1;
    return l_id;
  exception when no_data_found then return null;
  end user_id_by_email;

  function payroll_of(p_comp_id number) return number is
    l_id number;
  begin
    select payroll_id into l_id from (
      select payroll_id from pay_payrolls where comp_id = p_comp_id order by payroll_id)
     where rownum = 1;
    return l_id;
  end payroll_of;

  -- Remove the user's Colibri responsibility rows for company p_comp_id.
  -- p_keep_csv: responsibility names to keep; '[COLIBRI]%' rows not in it are
  -- removed. Null keep => remove ALL '[COLIBRI]%' (full revoke). Direct DML on
  -- the security table (no single-responsibility Popay API exists), strictly
  -- scoped to (user, this company's payroll, [COLIBRI]%).
  procedure remove_resps(p_user_id number, p_keep_csv varchar2, p_comp_id number) is
  begin
    delete from ppy_apex_sec_user_resp_t ur
     where ur.user_id = p_user_id
       and exists (select 1 from ppy_apex_sec_resp_t rr
                    where rr.resp_id = ur.resp_id and rr.resp_name like '[COLIBRI]%'
                      and (p_keep_csv is null
                           or instr(',' || p_keep_csv || ',', ',' || rr.resp_name || ',') = 0))
       and exists (select 1 from ppy_apex_sec_user_payrolls_v up
                     join pay_payrolls pp on pp.payroll_id = up.payroll_id
                    where up.user_payroll_id = ur.user_payroll_id and pp.comp_id = p_comp_id);
  end remove_resps;

  procedure list_admins(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_comp number := klb_session_pkg.g_ctx_comp_id;
  begin
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.open_array('admins');
    for u in (
      select distinct nvl(w.user_name, to_char(ur.user_id)) email, ur.user_id
        from ppy_apex_sec_user_resp_t     ur
        join ppy_apex_sec_resp_t          rr on rr.resp_id = ur.resp_id
        join ppy_apex_sec_user_payrolls_v up on up.user_payroll_id = ur.user_payroll_id
        join pay_payrolls                 pp on pp.payroll_id = up.payroll_id
        left join wwv_flow_users          w  on w.user_id = ur.user_id
       where pp.comp_id = l_comp and rr.resp_name like '[COLIBRI]%'
         and nvl(ur.active_flag, 'Y') = 'Y'
       order by email
    ) loop
      apex_json.open_object;
      apex_json.write('email', u.email);
      apex_json.open_array('roles');
      -- Roles held ON THE ACTIVE COMPANY only, de-duplicated (a resp may be
      -- granted via several payrolls of the same company).
      for r in (select distinct lower(regexp_replace(rr.resp_name, '^\[COLIBRI\]\[(.+)\]$', '\1')) role_code
                  from ppy_apex_sec_user_resp_t     ur
                  join ppy_apex_sec_resp_t          rr on rr.resp_id = ur.resp_id
                  join ppy_apex_sec_user_payrolls_v up on up.user_payroll_id = ur.user_payroll_id
                  join pay_payrolls                 pp on pp.payroll_id = up.payroll_id
                 where ur.user_id = u.user_id
                   and pp.comp_id = l_comp
                   and nvl(ur.active_flag, 'Y') = 'Y'
                   and nvl(up.active_flag, 'Y') = 'Y'
                   and rr.resp_name like '[COLIBRI][%' order by 1) loop
        apex_json.write(r.role_code);
      end loop;
      apex_json.close_array;
      apex_json.close_object;
    end loop;
    apex_json.close_array;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Admin list error: ' || sqlerrm;
      write_status(p_status, p_message);
  end list_admins;

  -- Does the user already hold this responsibility ON THIS company? (per-company,
  -- so a grant on another company does not mask a needed grant here.)
  function resp_count_on_company(p_user_id number, p_resp_id number, p_comp_id number) return pls_integer is
    l_cnt pls_integer;
  begin
    select count(*) into l_cnt
      from ppy_apex_sec_user_resp_t     ur
      join ppy_apex_sec_user_payrolls_v up on up.user_payroll_id = ur.user_payroll_id
      join pay_payrolls                 pp on pp.payroll_id = up.payroll_id
     where ur.user_id = p_user_id and ur.resp_id = p_resp_id and pp.comp_id = p_comp_id;
    return l_cnt;
  end resp_count_on_company;

  -- Grants base [COLIBRI] + the requested [COLIBRI][ROLE] to a user (creating the
  -- user if absent), on company p_comp_id's payroll. Additive. Runs in admin ctx.
  procedure grant_roles(p_email varchar2, p_first varchar2, p_last varchar2,
                        p_roles apex_t_varchar2, p_comp_id number) is
    l_app_id          number;
    l_workspace       apex_applications.workspace%type;
    l_user_id         number;
    l_payroll_id      number := payroll_of(p_comp_id);   -- resolved BEFORE admin ctx
    l_user_payroll_id number;
    l_resp_id         number;
    l_cnt             pls_integer;
  begin
    select resp_id, app_id into l_resp_id, l_app_id
      from ppy_apex_sec_resp_t where upper(resp_name) = upper(g_resp_base) and rownum = 1;
    select workspace into l_workspace
      from apex_applications where application_id = l_app_id and rownum = 1;

    klb_session_pkg.set_context;   -- admin defaults (privileged) — resets g_ctx_*

    begin
      select user_id into l_user_id from wwv_flow_users
       where upper(user_name) = upper(p_email) and rownum = 1;
    exception
      when no_data_found then
        l_user_id := ppy_apex_sec_users_api.create_user(
            p_login => p_email, p_prenom => nvl(p_first, p_email), p_nom => nvl(p_last, ' ')
          , p_description => 'Colibri admin', p_email => p_email
          , p_web_password => lower(rawtohex(sys_guid()))
          , p_workspace => l_workspace, p_account_expiry => null, p_account_locked => 'N'
          , p_change_password_on_first_use => 'N', p_dev_priv => null, p_send_notif => 'N');
    end;

    l_user_payroll_id := per_sec_group_profils_pkg.add_payroll_authorisation(
        p_user_id => l_user_id, p_payroll_id => l_payroll_id, p_start_date => trunc(sysdate));

    l_cnt := resp_count_on_company(l_user_id, l_resp_id, p_comp_id);
    if l_cnt = 0 then
      per_sec_group_profils_pkg.add_resp_authorisation(
          p_user_id => l_user_id, p_resp_id => l_resp_id, p_user_payroll_id => l_user_payroll_id
        , p_auto_attribution_flag => 'Y', p_start_date => trunc(sysdate));
    end if;

    for i in 1 .. p_roles.count loop
      begin
        select resp_id into l_resp_id from ppy_apex_sec_resp_t
         where upper(resp_name) = upper('[COLIBRI][' || upper(p_roles(i)) || ']') and rownum = 1;
        l_cnt := resp_count_on_company(l_user_id, l_resp_id, p_comp_id);
        if l_cnt = 0 then
          per_sec_group_profils_pkg.add_resp_authorisation(
              p_user_id => l_user_id, p_resp_id => l_resp_id, p_user_payroll_id => l_user_payroll_id
            , p_auto_attribution_flag => 'Y', p_start_date => trunc(sysdate));
        end if;
      exception when no_data_found then null; end;
    end loop;
  end grant_roles;

  procedure read_roles(p_params clob, p_roles out apex_t_varchar2) is
  begin
    p_roles := apex_t_varchar2();
    for i in 1 .. nvl(apex_json.get_count('roles'), 0) loop
      p_roles.extend; p_roles(p_roles.count) := apex_json.get_varchar2('roles[%d]', i);
    end loop;
  end read_roles;

  procedure invite_admin(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_comp  number := klb_session_pkg.g_ctx_comp_id;   -- capture BEFORE admin ctx
    l_email varchar2(512);  l_roles apex_t_varchar2;
  begin
    apex_json.parse(p_params);
    l_email := apex_json.get_varchar2('email');
    if l_email is null then
      p_status := '400'; p_message := 'E-mail is required.';
      write_status(p_status, p_message); return;
    end if;
    read_roles(p_params, l_roles);
    if l_roles.count = 0 then l_roles.extend; l_roles(1) := 'support'; end if;
    grant_roles(l_email, apex_json.get_varchar2('first_name'), apex_json.get_varchar2('last_name'), l_roles, l_comp);
    commit;
    p_status := '201';
    write_status('201', 'Administrator invited. They can set their password via "forgot password".');
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Invite error: ' || sqlerrm;
      write_status(p_status, p_message);
  end invite_admin;

  procedure set_roles(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_comp  number := klb_session_pkg.g_ctx_comp_id;   -- capture BEFORE admin ctx
    l_email varchar2(512);  l_roles apex_t_varchar2;
    l_uid   number;  l_keep varchar2(1000);
  begin
    apex_json.parse(p_params);
    l_email := apex_json.get_varchar2('email');
    if l_email is null then
      p_status := '400'; p_message := 'E-mail is required.';
      write_status(p_status, p_message); return;
    end if;
    read_roles(p_params, l_roles);
    l_uid := user_id_by_email(l_email);
    grant_roles(l_email, null, null, l_roles, l_comp);   -- grant base + requested

    l_keep := '[COLIBRI]';
    for i in 1 .. l_roles.count loop
      l_keep := l_keep || ',[COLIBRI][' || upper(l_roles(i)) || ']';
    end loop;
    if l_uid is not null then remove_resps(l_uid, l_keep, l_comp); end if;
    commit;
    p_status := '200';
    write_status('200', 'Roles updated.');
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Set roles error: ' || sqlerrm;
      write_status(p_status, p_message);
  end set_roles;

  procedure revoke_admin(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_comp  number := klb_session_pkg.g_ctx_comp_id;
    l_email varchar2(512);  l_uid number;
  begin
    apex_json.parse(p_params);
    l_email := apex_json.get_varchar2('email');
    if upper(l_email) = upper(klb_session_pkg.g_ctx_user_name) then
      p_status := '400'; p_message := 'You cannot revoke your own access.';
      write_status(p_status, p_message); return;
    end if;
    l_uid := user_id_by_email(l_email);
    if l_uid is null then
      p_status := '404'; p_message := 'User not found.';
      write_status(p_status, p_message); return;
    end if;
    remove_resps(l_uid, null, l_comp);   -- remove all [COLIBRI]% for this company
    commit;
    p_status := '200';
    write_status('200', 'Administrator access revoked.');
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Revoke error: ' || sqlerrm;
      write_status(p_status, p_message);
  end revoke_admin;

end klb_admin_pkg;
/
