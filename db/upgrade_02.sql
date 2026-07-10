--------------------------------------------------------------------------------
-- upgrade_02.sql — Colibri Desktop backend delta (points 4,5,7,8 + SSO contract)
-- Adds: settings & contacts tables (+TAPI), config package, real admin revoke +
-- true set_roles, invoice document (base64), demo-data seeding at provisioning,
-- SSO contract endpoint. Idempotent-safe (CREATE OR REPLACE; new tables guarded).
-- Run as ktoure[brutus_prod] on DEV, after the base install.
--------------------------------------------------------------------------------
set define off
set serveroutput on

prompt == New tables (guarded: skip if they already exist) ==
declare
  procedure mk(p_ddl varchar2) is
  begin execute immediate p_ddl; exception when others then
    if sqlcode = -955 then null; else raise; end if;  -- ORA-00955 name already used
  end;
begin
  mk('create table klb_setting_t (
        setting_id number primary key, instance_id number not null, payload clob,
        create_by varchar2(256), creation_date date default sysdate,
        last_update_by varchar2(256), last_update_date date default sysdate, lock_number number default 1,
        constraint klb_setting_inst_uk unique (instance_id),
        constraint klb_setting_payload_ck check (payload is null or payload is json))');
  mk('create table klb_contact_t (
        contact_id number primary key, instance_id number not null, contact_code varchar2(32) not null,
        name varchar2(256), email varchar2(512), phone varchar2(64),
        create_by varchar2(256), creation_date date default sysdate,
        last_update_by varchar2(256), last_update_date date default sysdate, lock_number number default 1,
        constraint klb_contact_uk unique (instance_id, contact_code))');
  mk('create sequence klb_setting_seq start with 1 nocache');
  mk('create sequence klb_contact_seq start with 1 nocache');
end;
/

prompt == Generate TAPIs for the 2 new tables ==
begin
  util.om_tapigen.compile_api(p_table_name => 'KLB_SETTING_T', p_api_name => 'KLB_SETTING_TAPI',
      p_sequence_name => 'KLB_SETTING_SEQ', p_row_version_column_mapping => 'lock_number');
  util.om_tapigen.compile_api(p_table_name => 'KLB_CONTACT_T', p_api_name => 'KLB_CONTACT_TAPI',
      p_sequence_name => 'KLB_CONTACT_SEQ', p_row_version_column_mapping => 'lock_number');
end;
/

prompt == Packages (new + updated) ==
@@packages/KLB_CZ_CONFIG_PKG.sql
@@packages/KLB_ADMIN_PKG.sql
@@packages/KLB_BILLING_PKG.sql
@@packages/KLB_ONBOARDING_PKG.pkb
@@packages/KLB_DISPATCH_PKG.sql

prompt == REST module (adds auth/sso; re-runs handlers idempotently) ==
@@rest/KLB_COLIBRI_module.sql

prompt == Recompile any invalid klb_ package ==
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

prompt == Re-seed the registry (adds CZ_SETTINGS_*/CZ_CONTACT_*) ==
@@setup/KLB_API_REGISTRY_SEED.sql

prompt == Verify ==
select object_name, object_type, status from user_objects
 where object_name like 'KLB%' and status = 'INVALID' order by 1;
prompt (aucune ligne ci-dessus = tout VALID)
