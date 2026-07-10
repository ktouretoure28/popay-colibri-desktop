--------------------------------------------------------------------------------
-- upgrade_05.sql — Covered legislations (SN + MA initially).
-- KLB_LEGISLATION_T + TAPI + seed; ONB_LEGISLATIONS restricted to covered rows;
-- create_instance rejects uncovered legislations. Idempotent-safe.
--------------------------------------------------------------------------------
set define off
set serveroutput on

prompt == Table + sequence (guarded) ==
declare
  procedure mk(p_ddl varchar2) is
  begin execute immediate p_ddl; exception when others then
    if sqlcode = -955 then null; else raise; end if;
  end;
begin
  mk('create table klb_legislation_t (
        legislation_id number primary key, legislation varchar2(32) not null,
        name varchar2(256), display_order number, active_flag varchar2(1) default ''Y'',
        create_by varchar2(256), creation_date date default sysdate,
        last_update_by varchar2(256), last_update_date date default sysdate, lock_number number default 1,
        constraint klb_legislation_uk unique (legislation),
        constraint klb_legislation_act_ck check (active_flag in (''Y'',''N'')))');
  mk('create sequence klb_legislation_seq start with 1 nocache');
end;
/

prompt == TAPI ==
begin
  util.om_tapigen.compile_api(p_table_name => 'KLB_LEGISLATION_T', p_api_name => 'KLB_LEGISLATION_TAPI',
      p_sequence_name => 'KLB_LEGISLATION_SEQ', p_row_version_column_mapping => 'lock_number');
end;
/

prompt == Seed (SN + MA) ==
@@setup/KLB_LEGISLATION_SEED.sql

prompt == Onboarding package (LOV filtrée + contrôle) ==
@@packages/KLB_ONBOARDING_PKG.pkb

prompt == Recompile invalid klb_ packages ==
begin
  for pass in 1 .. 2 loop
    for c in (select object_name, object_type from user_objects
               where object_name like 'KLB%' and object_type in ('PACKAGE','PACKAGE BODY') and status = 'INVALID') loop
      begin
        if c.object_type = 'PACKAGE' then execute immediate 'alter package ' || c.object_name || ' compile';
        else execute immediate 'alter package ' || c.object_name || ' compile body'; end if;
      exception when others then null; end;
    end loop;
  end loop;
end;
/

prompt == Verify (no rows = all VALID) ==
select object_name, object_type, status from user_objects
 where object_name like 'KLB%' and status = 'INVALID' order by 1;
