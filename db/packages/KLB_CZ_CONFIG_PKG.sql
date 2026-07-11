--------------------------------------------------------------------------------
-- Package : KLB_CZ_CONFIG_PKG
-- Theme   : Client Zone - settings, module config & key contacts (Colibri Desktop)
-- Role    : Reached via the SECURED dispatcher.
--             CZ_SETTINGS_GET  (appadmin) -> { settings: <json string> }
--             CZ_SETTINGS_SAVE (appadmin) -> stores the whole settings JSON
--                                            (localisation/perso/notif + module_config)
--             CZ_CONTACT_LIST  (*)        -> customer key contacts
--             CZ_CONTACT_SAVE  (appadmin) -> upsert a key contact
--           Settings live as one JSON payload per instance (klb_setting_t); the
--           frontend sends the full object back on save. DML via TAPI.
--------------------------------------------------------------------------------
create or replace package klb_cz_config_pkg as
  procedure get_settings (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure save_settings(p_params clob, p_status out varchar2, p_message out varchar2);
  procedure list_contacts(p_params clob, p_status out varchar2, p_message out varchar2);
  procedure save_contact (p_params clob, p_status out varchar2, p_message out varchar2);
  -- Company logo (stored in the existing Popay store ppy_doc_company_prefs,
  -- shown on payslips & portal). Base64 transport; keep the image small.
  procedure get_logo     (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure save_logo    (p_params clob, p_status out varchar2, p_message out varchar2);
  -- Per-user personalisation override (any [COLIBRI] user): wins over company.
  procedure set_my_theme (p_params clob, p_status out varchar2, p_message out varchar2);
end klb_cz_config_pkg;
/
create or replace package body klb_cz_config_pkg as

  procedure write_status(p_status varchar2, p_message varchar2) is
  begin
    apex_json.open_object; apex_json.write('status', p_status);
    apex_json.write('message', p_message); apex_json.close_object;
  end write_status;

  procedure get_settings(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := klb_clientzone_pkg.current_instance_id;
    l_payload  clob;
  begin
    p_status := '200';
    begin
      select payload into l_payload from klb_setting_t where instance_id = l_instance;
    exception when no_data_found then l_payload := to_clob('{}'); end;
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('settings', nvl(l_payload, to_clob('{}')));
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Settings get error: ' || sqlerrm;
      write_status(p_status, p_message);
  end get_settings;

  procedure save_settings(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := klb_clientzone_pkg.current_instance_id;
    l_pk       number;
    l_row      klb_setting_t%rowtype;
  begin
    -- The whole params object IS the settings payload. (A reserved _comp_id key
    -- injected by the BFF may be present; it is harmless — reads use json_value
    -- on named keys only.)
    begin
      select setting_id into l_pk from klb_setting_t where instance_id = l_instance;
      l_row := klb_setting_tapi.read_row(p_setting_id => l_pk);
      l_row.payload := p_params;
      klb_setting_tapi.update_row(p_row => l_row);
    exception
      when no_data_found then
        l_row := null;
        l_row.instance_id := l_instance;
        l_row.payload := p_params;
        l_pk := klb_setting_tapi.create_row(p_row => l_row);
    end;
    commit;
    p_status := '200';
    write_status('200', 'Settings saved.');
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Settings save error: ' || sqlerrm;
      write_status(p_status, p_message);
  end save_settings;

  --------------------------------------------------------------------------
  -- Company logo — read from the existing Popay store ppy_doc_company_prefs
  -- for the ACTIVE company (g_ctx_comp_id), returned base64.
  --------------------------------------------------------------------------
  procedure get_logo(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_comp number := klb_session_pkg.g_ctx_comp_id;
    l_blob blob;
    l_mime varchar2(256);
    l_fn   varchar2(512);
  begin
    begin
      select dcp_logo, dcp_logo_mime, dcp_logo_filename
        into l_blob, l_mime, l_fn
        from ppy_doc_company_prefs
       where comp_id = l_comp and rownum = 1;
    exception when no_data_found then l_blob := null; end;
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    if l_blob is not null and dbms_lob.getlength(l_blob) > 0 then
      apex_json.write('has_logo', true);
      apex_json.write('mime', nvl(l_mime, 'image/png'));
      apex_json.write('filename', l_fn);
      apex_json.write('content_b64', apex_web_service.blob2clobbase64(l_blob));
    else
      apex_json.write('has_logo', false);
    end if;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Logo get error: ' || sqlerrm;
      write_status(p_status, p_message);
  end get_logo;

  --------------------------------------------------------------------------
  -- Company logo — store into ppy_doc_company_prefs for the ACTIVE company.
  -- Scoped write on the logo columns only (row upserted if absent). Image is
  -- resized client-side to stay small (base64 < 32 KB).
  --------------------------------------------------------------------------
  procedure save_logo(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_comp number := klb_session_pkg.g_ctx_comp_id;
    l_b64  varchar2(32767);
    l_mime varchar2(256);
    l_fn   varchar2(512);
    l_blob blob;
    l_cnt  pls_integer;
    l_id   number;
  begin
    apex_json.parse(p_params);
    l_b64  := apex_json.get_varchar2('content_b64');
    l_mime := nvl(apex_json.get_varchar2('mime'), 'image/png');
    l_fn   := substr(nvl(apex_json.get_varchar2('filename'), 'logo.png'), 1, 512);
    if l_b64 is null then
      p_status := '400'; p_message := 'content_b64 is required.';
      write_status(p_status, p_message); return;
    end if;
    l_blob := apex_web_service.clobbase642blob(to_clob(l_b64));

    select count(*) into l_cnt from ppy_doc_company_prefs where comp_id = l_comp;
    if l_cnt > 0 then
      update ppy_doc_company_prefs
         set dcp_logo = l_blob, dcp_logo_mime = l_mime, dcp_logo_filename = l_fn,
             dcp_logo_lastchange = sysdate, last_update_date = sysdate
       where comp_id = l_comp;
    else
      select ppy_doc_company_prefs_seq.nextval into l_id from dual;
      insert into ppy_doc_company_prefs
        (dcp_id, comp_id, dcp_logo, dcp_logo_mime, dcp_logo_filename, dcp_logo_lastchange, creation_date)
      values
        (l_id, l_comp, l_blob, l_mime, l_fn, sysdate, sysdate);
    end if;
    commit;
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('has_logo', true);
    apex_json.close_object;
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Logo save error: ' || sqlerrm;
      write_status(p_status, p_message);
  end save_logo;

  --------------------------------------------------------------------------
  -- Per-user look override, stored in the Popay user preference KLB_USER_THEME.
  -- Wins over the company settings (resolved in CZ_SESSION). Any [COLIBRI] user.
  --------------------------------------------------------------------------
  procedure set_my_theme(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_user  number := klb_session_pkg.g_ctx_user_id;
    l_reset boolean;
    l_acc   varchar2(32);
    l_font  varchar2(32);
    l_size  varchar2(32);
    l_lang  varchar2(16);
    l_json  varchar2(400);
    function q(p varchar2) return varchar2 is
    begin
      if p is null then return 'null'; end if;
      return '"' || replace(replace(p, '\', ''), '"', '') || '"';  -- keep JSON safe
    end q;
  begin
    apex_json.parse(p_params);
    l_reset := nvl(apex_json.get_boolean('reset'), false);
    if l_reset then
      a0_preferences_pkg.set_preference(
        p_pref_code => 'KLB_USER_THEME', p_comp_id => null, p_user_id => l_user
      , p_emp_id => null, p_legislation => null, p_prefs_value => null);
    else
      l_acc  := substr(apex_json.get_varchar2('accent'), 1, 16);
      l_font := substr(apex_json.get_varchar2('font'), 1, 16);
      l_size := substr(apex_json.get_varchar2('textsize'), 1, 16);
      l_lang := substr(apex_json.get_varchar2('lang'), 1, 8);
      l_json := '{"accent":' || q(l_acc) || ',"font":' || q(l_font)
             || ',"textsize":' || q(l_size) || ',"lang":' || q(l_lang) || '}';
      a0_preferences_pkg.set_preference(
        p_pref_code => 'KLB_USER_THEME', p_comp_id => null, p_user_id => l_user
      , p_emp_id => null, p_legislation => null, p_prefs_value => l_json);
    end if;
    commit;
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('reset', l_reset);
    apex_json.close_object;
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Theme save error: ' || sqlerrm;
      write_status(p_status, p_message);
  end set_my_theme;

  procedure list_contacts(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := klb_clientzone_pkg.current_instance_id;
  begin
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.open_array('contacts');
    for r in (select contact_code, name, email, phone from klb_contact_t
               where instance_id = l_instance order by contact_code) loop
      apex_json.open_object;
      apex_json.write('contact_code', r.contact_code);
      apex_json.write('name', r.name);
      apex_json.write('email', r.email);
      apex_json.write('phone', r.phone);
      apex_json.close_object;
    end loop;
    apex_json.close_array;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Contacts error: ' || sqlerrm;
      write_status(p_status, p_message);
  end list_contacts;

  procedure save_contact(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := klb_clientzone_pkg.current_instance_id;
    l_code     varchar2(32);
    l_pk       number;
    l_row      klb_contact_t%rowtype;
  begin
    apex_json.parse(p_params);
    l_code := apex_json.get_varchar2('contact_code');
    if l_code is null then
      p_status := '400'; p_message := 'contact_code is required.';
      write_status(p_status, p_message); return;
    end if;
    begin
      select contact_id into l_pk from klb_contact_t
       where instance_id = l_instance and contact_code = l_code;
      l_row := klb_contact_tapi.read_row(p_contact_id => l_pk);
      l_row.name  := apex_json.get_varchar2('name');
      l_row.email := apex_json.get_varchar2('email');
      l_row.phone := apex_json.get_varchar2('phone');
      klb_contact_tapi.update_row(p_row => l_row);
    exception
      when no_data_found then
        l_row := null;
        l_row.instance_id  := l_instance;
        l_row.contact_code := l_code;
        l_row.name  := apex_json.get_varchar2('name');
        l_row.email := apex_json.get_varchar2('email');
        l_row.phone := apex_json.get_varchar2('phone');
        l_pk := klb_contact_tapi.create_row(p_row => l_row);
    end;
    commit;
    p_status := '200';
    write_status('200', 'Contact saved.');
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Contact save error: ' || sqlerrm;
      write_status(p_status, p_message);
  end save_contact;

end klb_cz_config_pkg;
/
