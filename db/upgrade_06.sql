--------------------------------------------------------------------------------
-- upgrade_06.sql — Multi-company (active company per user, single token).
-- * KLB_SESSION_PKG: set_context_by_comp_id overload (context by comp_id)
-- * KLB_CLIENTZONE_PKG: helpers (has_colibri/first_company/resolve_active_company)
--   + CZ_MY_COMPANIES + CZ_SET_DEFAULT_COMPANY ; get_session roles scoped to the
--   active company (+ comp_id / companies_count)
-- * KLB_DISPATCH_PKG: resolve ACTIVE company (_comp_id -> default pref -> single
--   -> 409), per-company responsibility check, context on the active company
-- * Preference KLB_DEFAULT_COMPANY (A0_PREFERENCES) + registry entries
-- Run as ktoure[brutus_prod] on DEV. Additive; no existing object altered.
--------------------------------------------------------------------------------
set define off
set serveroutput on

prompt == Preference definition (KLB_DEFAULT_COMPANY) ==
@@setup/KLB_PREFERENCE_SEED.sql

prompt == Session package (context by comp_id) ==
@@packages/KLB_SESSION_PKG.pks
@@packages/KLB_SESSION_PKG.pkb

prompt == Client Zone package (helpers + CZ_MY_COMPANIES / CZ_SET_DEFAULT_COMPANY) ==
@@packages/KLB_CLIENTZONE_PKG.pks
@@packages/KLB_CLIENTZONE_PKG.pkb

prompt == Secured dispatcher (active company) ==
@@packages/KLB_DISPATCH_PKG.sql

prompt == Registry (adds CZ_MY_COMPANIES + CZ_SET_DEFAULT_COMPANY) ==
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
