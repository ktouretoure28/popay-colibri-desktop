--------------------------------------------------------------------------------
-- upgrade_07.sql — Company logo (real Popay store).
-- CZ_LOGO_GET / CZ_LOGO_SAVE in KLB_CZ_CONFIG_PKG read/write the logo in the
-- existing Popay table ppy_doc_company_prefs (BLOB, base64 transport, scoped to
-- the active comp_id). Dispatcher routes + registry entries (appadmin).
-- Run as ktoure[brutus_prod] on DEV. Additive.
--------------------------------------------------------------------------------
set define off
set serveroutput on

prompt == Config package (logo get/save) ==
@@packages/KLB_CZ_CONFIG_PKG.sql

prompt == Secured dispatcher (logo routes) ==
@@packages/KLB_DISPATCH_PKG.sql

prompt == Registry (adds CZ_LOGO_GET / CZ_LOGO_SAVE) ==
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
