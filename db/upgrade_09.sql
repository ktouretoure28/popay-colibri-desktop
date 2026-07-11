--------------------------------------------------------------------------------
-- upgrade_09.sql — Popay contacts per legislation.
-- KLB_POPAY_CONTACT_T (+ seq + TAPI) + seed (SN/MA/DEFAULT); CZ_POPAY_CONTACTS
-- returns the contacts for the company's legislation (fallback DEFAULT).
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
  mk('create table klb_popay_contact_t (
        popay_contact_id number primary key, legislation varchar2(32) not null,
        contact_type varchar2(24) not null, role_label varchar2(128), name varchar2(256),
        email varchar2(256), phone varchar2(64), action_label varchar2(128), action_icon varchar2(64),
        initials varchar2(8), accent varchar2(16), icon varchar2(64), display_order number,
        active_flag varchar2(1) default ''Y'', create_by varchar2(256), creation_date date default sysdate,
        last_update_by varchar2(256), last_update_date date default sysdate, lock_number number default 1,
        constraint klb_popay_contact_uk unique (legislation, contact_type))');
  mk('create sequence klb_popay_contact_seq start with 1 nocache');
end;
/

prompt == TAPI ==
begin
  util.om_tapigen.compile_api(p_table_name => 'KLB_POPAY_CONTACT_T', p_api_name => 'KLB_POPAY_CONTACT_TAPI',
      p_sequence_name => 'KLB_POPAY_CONTACT_SEQ', p_row_version_column_mapping => 'lock_number');
end;
/

prompt == Seed (SN / MA / DEFAULT) ==
@@setup/KLB_POPAY_CONTACT_SEED.sql

prompt == Client Zone package (CZ_POPAY_CONTACTS) ==
@@packages/KLB_CLIENTZONE_PKG.pks
@@packages/KLB_CLIENTZONE_PKG.pkb

prompt == Dispatcher + registry ==
@@packages/KLB_DISPATCH_PKG.sql
@@setup/KLB_API_REGISTRY_SEED.sql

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
