--------------------------------------------------------------------------------
-- upgrade_03.sql — Modules & options catalogue with per-legislation pricing.
-- Adds KLB_MODULE_T (catalogue + default price + icon) and KLB_MODULE_LEG_T
-- (legislation price override — wins when present — and exclusion flag),
-- generates their TAPIs, seeds the catalogue, and rewires CZ_OPTION_LIST /
-- CZ_OPTION_TOGGLE. Idempotent-safe. Run as ktoure[brutus_prod] on DEV.
--------------------------------------------------------------------------------
set define off
set serveroutput on

prompt == New tables (guarded) ==
declare
  procedure mk(p_ddl varchar2) is
  begin execute immediate p_ddl; exception when others then
    if sqlcode = -955 then null; else raise; end if;
  end;
begin
  mk('create table klb_module_t (
        module_id number primary key, module_code varchar2(32) not null,
        module_type varchar2(16) default ''MODULE'', name varchar2(256),
        description varchar2(1000), icon varchar2(64),
        core_flag varchar2(1) default ''N'', price number(10,2),
        display_order number, active_flag varchar2(1) default ''Y'',
        create_by varchar2(256), creation_date date default sysdate,
        last_update_by varchar2(256), last_update_date date default sysdate, lock_number number default 1,
        constraint klb_module_code_uk unique (module_code),
        constraint klb_module_type_ck check (module_type in (''MODULE'',''OPTION'')))');
  mk('create table klb_module_leg_t (
        module_leg_id number primary key, module_id number not null,
        legislation varchar2(32) not null, price number(10,2),
        excluded_flag varchar2(1) default ''N'',
        create_by varchar2(256), creation_date date default sysdate,
        last_update_by varchar2(256), last_update_date date default sysdate, lock_number number default 1,
        constraint klb_module_leg_uk unique (module_id, legislation),
        constraint klb_module_leg_excl_ck check (excluded_flag in (''Y'',''N'')))');
  mk('create sequence klb_module_seq start with 1 nocache');
  mk('create sequence klb_module_leg_seq start with 1 nocache');
end;
/

prompt == Generate TAPIs ==
begin
  util.om_tapigen.compile_api(p_table_name => 'KLB_MODULE_T', p_api_name => 'KLB_MODULE_TAPI',
      p_sequence_name => 'KLB_MODULE_SEQ', p_row_version_column_mapping => 'lock_number');
  util.om_tapigen.compile_api(p_table_name => 'KLB_MODULE_LEG_T', p_api_name => 'KLB_MODULE_LEG_TAPI',
      p_sequence_name => 'KLB_MODULE_LEG_SEQ', p_row_version_column_mapping => 'lock_number');
end;
/

prompt == Seed the catalogue ==
@@setup/KLB_MODULE_SEED.sql

prompt == Updated package (CZ_OPTION_LIST / TOGGLE) ==
@@packages/KLB_CLIENTZONE_PKG.pkb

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
