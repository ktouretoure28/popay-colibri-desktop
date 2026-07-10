--------------------------------------------------------------------------------
-- Package : KLB_ONB_TASK_PKG
-- Theme   : Onboarding guided first-payroll tasks (Colibri Desktop)
-- Role    : Backs the post-creation "app" phase: 6 guided tasks, each a
--           3-screen mini-wizard with a status (TODO / IN_PROGRESS / READY).
--           Reached through the authenticated dispatcher (POST /execute):
--             ONB_TASK_LIST  -> list the 6 tasks + statuses for the instance
--             ONB_TASK_GET   -> one task (status, current_screen, saved payload)
--             ONB_TASK_SAVE  -> save a screen's answers, advance status
--           The instance is resolved from the connected company
--           (klb_session_pkg.g_ctx_comp_id). Each theme procedure shares the
--           dispatcher signature (p_params, p_status out, p_message out).
--
--           The task business logic ultimately wraps the existing, battle-tested
--           payroll procedures (elements, employees, cycle/validation from the
--           mobile catalog); until wired, SAVE persists the guided payload and
--           moves the status, which is enough to drive the UI.
--------------------------------------------------------------------------------
create or replace package klb_onb_task_pkg as
  procedure list_tasks(p_params clob, p_status out varchar2, p_message out varchar2);
  procedure get_task  (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure save_task (p_params clob, p_status out varchar2, p_message out varchar2);
end klb_onb_task_pkg;
/
create or replace package body klb_onb_task_pkg as

  procedure write_status(p_status varchar2, p_message varchar2) is
  begin
    apex_json.open_object;
    apex_json.write('status', p_status);
    apex_json.write('message', p_message);
    apex_json.close_object;
  end write_status;

  -- Resolve the connected user's instance from the restored session company.
  function current_instance_id return number is
    l_id   number;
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

  procedure list_tasks(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance   number := current_instance_id;
  begin
    if l_instance is null then
      p_status := '404'; p_message := 'No instance for the connected account.';
      write_status(p_status, p_message); return;
    end if;
    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.open_array('tasks');
    for r in (
      select task_code, status, current_screen
        from klb_onb_task_t
       where instance_id = l_instance
       order by onb_task_id
    ) loop
      apex_json.open_object;
      apex_json.write('task_code', r.task_code);
      apex_json.write('status', r.status);
      apex_json.write('current_screen', r.current_screen);
      apex_json.close_object;
    end loop;
    apex_json.close_array;
    apex_json.close_object;
  exception
    when others then
      p_status := '500'; p_message := 'Task list error: ' || sqlerrm;
      write_status(p_status, p_message);
  end list_tasks;

  procedure get_task(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance   number := current_instance_id;
    l_code       varchar2(32);
    l_status     varchar2(16);
    l_screen     number;
    l_payload    clob;
  begin
    apex_json.parse(p_params);
    l_code := apex_json.get_varchar2('task_code');
    if l_instance is null or l_code is null then
      p_status := '400'; p_message := 'Missing task_code or no instance.';
      write_status(p_status, p_message); return;
    end if;

    select status, current_screen, payload
      into l_status, l_screen, l_payload
      from klb_onb_task_t
     where instance_id = l_instance and task_code = l_code;

    p_status := '200';
    apex_json.open_object;
    apex_json.write('status', '200');
    apex_json.write('task_code', l_code);
    apex_json.write('task_status', l_status);
    apex_json.write('current_screen', l_screen);
    apex_json.write('payload', nvl(l_payload, to_clob('{}')));
    apex_json.close_object;
  exception
    when no_data_found then
      p_status := '404'; p_message := 'Task not found.';
      write_status(p_status, p_message);
    when others then
      p_status := '500'; p_message := 'Task get error: ' || sqlerrm;
      write_status(p_status, p_message);
  end get_task;

  procedure save_task(p_params clob, p_status out varchar2, p_message out varchar2) is
    l_instance   number := current_instance_id;
    l_code       varchar2(32);
    l_screen     number;
    l_new_status varchar2(16);
    l_payload    clob;
    l_pk         number;
    l_row        klb_onb_task_t%rowtype;
  begin
    apex_json.parse(p_params);
    l_code       := apex_json.get_varchar2('task_code');
    l_screen     := apex_json.get_number('current_screen');
    l_new_status := apex_json.get_varchar2('status');           -- optional explicit status
    l_payload    := apex_json.get_clob('payload');

    if l_instance is null or l_code is null then
      p_status := '400'; p_message := 'Missing task_code or no instance.';
      write_status(p_status, p_message); return;
    end if;

    begin
      select onb_task_id into l_pk from klb_onb_task_t
       where instance_id = l_instance and task_code = l_code;
    exception
      when no_data_found then
        p_status := '404'; p_message := 'Task not found.';
        write_status(p_status, p_message); return;
    end;

    -- DML via TAPI (read current row -> update).
    l_row := klb_onb_task_tapi.read_row(p_onb_task_id => l_pk);
    l_row.current_screen := nvl(l_screen, l_row.current_screen);
    if l_payload is not null then l_row.payload := l_payload; end if;
    l_row.status := coalesce(
                      l_new_status,
                      case when nvl(l_screen, l_row.current_screen) >= 3 then 'READY'
                           else 'IN_PROGRESS' end);
    klb_onb_task_tapi.update_row(p_row => l_row);
    commit;

    p_status := '200';
    write_status('200', 'Task saved.');
  exception
    when others then
      rollback;
      p_status := '500'; p_message := 'Task save error: ' || sqlerrm;
      write_status(p_status, p_message);
  end save_task;

end klb_onb_task_pkg;
/
