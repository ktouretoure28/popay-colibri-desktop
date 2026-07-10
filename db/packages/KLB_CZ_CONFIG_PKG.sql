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
    -- The whole params object IS the settings payload.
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
