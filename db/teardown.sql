--------------------------------------------------------------------------------
-- teardown.sql - drop ALL klb_ objects (Colibri Desktop) — DEV convenience.
-- Drops klb_ packages (incl. generated *_TAPI), tables (cascade), sequences.
-- Does NOT drop the shared Colibri responsibilities or khadim_dev. Ignores
-- errors. Use to reset before a clean @install.sql.
--------------------------------------------------------------------------------
set serveroutput on
begin
  -- Packages first (they depend on tables/TAPIs).
  for o in (select object_name from user_objects
             where object_name like 'KLB\_%' escape '\'
               and object_type = 'PACKAGE') loop
    begin execute immediate 'drop package ' || o.object_name;
    exception when others then dbms_output.put_line('skip pkg ' || o.object_name || ': ' || sqlerrm); end;
  end loop;

  -- Tables (cascade constraints, purge).
  for o in (select object_name from user_objects
             where object_name like 'KLB\_%' escape '\'
               and object_type = 'TABLE') loop
    begin execute immediate 'drop table ' || o.object_name || ' cascade constraints purge';
    exception when others then dbms_output.put_line('skip tab ' || o.object_name || ': ' || sqlerrm); end;
  end loop;

  -- Sequences.
  for o in (select object_name from user_objects
             where object_name like 'KLB\_%' escape '\'
               and object_type = 'SEQUENCE') loop
    begin execute immediate 'drop sequence ' || o.object_name;
    exception when others then dbms_output.put_line('skip seq ' || o.object_name || ': ' || sqlerrm); end;
  end loop;
end;
/
prompt === remaining klb_ objects (should be none) ===
select object_name, object_type from user_objects where object_name like 'KLB\_%' escape '\' order by 1;
