--------------------------------------------------------------------------------
-- upgrade_08.sql — Per-user personalisation override.
-- Preference KLB_USER_THEME (per-user JSON accent/font/textsize) that WINS over
-- the company settings; CZ_SESSION resolves the effective theme; CZ_MYTHEME_SET
-- lets any [COLIBRI] user set/reset their own override. Additive.
--------------------------------------------------------------------------------
set define off
set serveroutput on

prompt == Preferences (KLB_DEFAULT_COMPANY + KLB_USER_THEME) ==
@@setup/KLB_PREFERENCE_SEED.sql

prompt == Client Zone package (session overlay of user theme) ==
@@packages/KLB_CLIENTZONE_PKG.pkb

prompt == Config package (CZ_MYTHEME_SET) ==
@@packages/KLB_CZ_CONFIG_PKG.sql

prompt == Secured dispatcher (route) ==
@@packages/KLB_DISPATCH_PKG.sql

prompt == Registry (adds CZ_MYTHEME_SET) ==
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
