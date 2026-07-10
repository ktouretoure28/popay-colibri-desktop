--------------------------------------------------------------------------------
-- Package : KLB_TICKET_PKG
-- Theme   : Client Zone - Support tickets (Colibri Desktop)
-- Role    : Reached via the SECURED dispatcher ([COLIBRI][SUPPORT]).
--           Reads direct; create via KLB_TICKET_TAPI.
--             CZ_TICKET_LIST / CZ_TICKET_GET / CZ_TICKET_CREATE
--------------------------------------------------------------------------------
create or replace package klb_ticket_pkg as
  procedure list_tickets (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure get_ticket   (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure create_ticket(p_params clob, p_status out varchar2, p_message out varchar2);
end klb_ticket_pkg;
/
create or replace package body klb_ticket_pkg as

  procedure write_status(p_status varchar2, p_message varchar2) is
  begin
    apex_json.open_object; apex_json.write('status', p_status);
    apex_json.write('message', p_message); apex_json.close_object;
  end write_status;

  procedure list_tickets(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := klb_clientzone_pkg.current_instance_id;
  begin
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.open_array('tickets');
    for r in (select ticket_id, subject, category, priority, status,
                     to_char(creation_date,'YYYY-MM-DD') dt, created_by
                from klb_ticket_t where instance_id = l_instance
               order by creation_date desc) loop
      apex_json.open_object;
      apex_json.write('ticket_id', r.ticket_id);
      apex_json.write('subject', r.subject);
      apex_json.write('category', r.category);
      apex_json.write('priority', r.priority);
      apex_json.write('status', r.status);
      apex_json.write('date', r.dt);
      apex_json.write('created_by', r.created_by);
      apex_json.close_object;
    end loop;
    apex_json.close_array;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Ticket list error: ' || sqlerrm;
      write_status(p_status, p_message);
  end list_tickets;

  procedure get_ticket(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := klb_clientzone_pkg.current_instance_id;
    l_id       number;
  begin
    apex_json.parse(p_params);
    l_id := apex_json.get_number('ticket_id');
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    for r in (select subject, body, category, priority, status,
                     to_char(creation_date,'YYYY-MM-DD') dt, created_by
                from klb_ticket_t where instance_id = l_instance and ticket_id = l_id) loop
      apex_json.write('subject', r.subject);
      apex_json.write('body', r.body);
      apex_json.write('category', r.category);
      apex_json.write('priority', r.priority);
      apex_json.write('status', r.status);
      apex_json.write('date', r.dt);
      apex_json.write('created_by', r.created_by);
    end loop;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Ticket get error: ' || sqlerrm;
      write_status(p_status, p_message);
  end get_ticket;

  procedure create_ticket(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance number := klb_clientzone_pkg.current_instance_id;
    l_row      klb_ticket_t%rowtype;
    l_id       number;
  begin
    apex_json.parse(p_params);
    l_row.instance_id := l_instance;
    l_row.subject     := apex_json.get_varchar2('subject');
    l_row.body        := apex_json.get_clob('body');
    l_row.category    := apex_json.get_varchar2('category');
    l_row.priority    := nvl(apex_json.get_varchar2('priority'), 'NORMAL');
    l_row.status      := 'OPEN';
    l_row.created_by  := klb_session_pkg.g_ctx_user_name;
    l_id := klb_ticket_tapi.create_row(p_row => l_row);
    commit;
    p_status := '201';
    apex_json.open_object;
    apex_json.write('status', '201');
    apex_json.write('ticket_id', l_id);
    apex_json.write('message', 'Ticket created.');
    apex_json.close_object;
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Ticket create error: ' || sqlerrm;
      write_status(p_status, p_message);
  end create_ticket;

end klb_ticket_pkg;
/
