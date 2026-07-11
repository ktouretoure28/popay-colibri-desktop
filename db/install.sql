--------------------------------------------------------------------------------
-- Installation - Colibri Desktop (klb_)
-- Run in BRUTUS_PROD (DEV) with SQLcl as ktoure[brutus_prod].
-- Order : tables -> generate TAPIs -> package specs -> package bodies
--         -> dispatchers -> REST module -> setup (responsibilities)
--         -> registry seed -> recompile -> verify.
--
-- Touches ONLY new klb_ objects. All table DML in the packages goes through the
-- generated *_TAPI APIs. Re-runnable (CREATE OR REPLACE; setup/seed idempotent).
--------------------------------------------------------------------------------
set define off
set serveroutput on

prompt ============================================================
prompt == 1) Tables
prompt ============================================================
@@tables/KLB_AUTHENTICATION_T.sql
@@tables/KLB_ONBOARDING_DRAFT_T.sql
@@tables/KLB_INSTANCE_T.sql
@@tables/KLB_ONB_TASK_T.sql
@@tables/KLB_CLIENTZONE_TABLES.sql
@@tables/KLB_API_REGISTRY_T.sql
@@tables/KLB_PROVISION_ERROR_T.sql
@@tables/KLB_PWD_RESET_T.sql
@@tables/KLB_SETTING_T.sql
@@tables/KLB_CONTACT_T.sql
@@tables/KLB_MODULE_T.sql
@@tables/KLB_MODULE_LEG_T.sql
@@tables/KLB_LEGISLATION_T.sql
@@tables/KLB_POPAY_CONTACT_T.sql

prompt == Sequences (numeric PKs)
@@tables/KLB_SEQUENCES.sql

prompt ============================================================
prompt == 2) Generate Table APIs (OM_TAPIGEN) - modifies the DB
prompt ============================================================
@@tapi/generate_tapis.sql

prompt ============================================================
prompt == 3) Package specifications
prompt ============================================================
@@packages/KLB_JWT_PKG.pks
@@packages/KLB_AUTH_PKG.pks
@@packages/KLB_OTP_PKG.pks
@@packages/KLB_SESSION_PKG.pks
@@packages/KLB_PWD_PKG.pks
@@packages/KLB_ONBOARDING_PKG.pks
@@packages/KLB_CLIENTZONE_PKG.pks

prompt ============================================================
prompt == 4) Package bodies + single-file packages
prompt ============================================================
@@packages/KLB_JWT_PKG.pkb
@@packages/KLB_SESSION_PKG.pkb
@@packages/KLB_AUTH_PKG.pkb
@@packages/KLB_OTP_PKG.pkb
@@packages/KLB_PWD_PKG.pkb
@@packages/KLB_ONBOARDING_PKG.pkb
@@packages/KLB_CLIENTZONE_PKG.pkb
@@packages/KLB_ONB_TASK_PKG.sql
@@packages/KLB_BILLING_PKG.sql
@@packages/KLB_ADMIN_PKG.sql
@@packages/KLB_TICKET_PKG.sql
@@packages/KLB_CZ_CONFIG_PKG.sql

prompt ============================================================
prompt == 5) Dispatchers (public + secured)
prompt ============================================================
@@packages/KLB_PUBLIC_DISPATCH_PKG.sql
@@packages/KLB_DISPATCH_PKG.sql

prompt ============================================================
prompt == 6) REST module
prompt ============================================================
@@rest/KLB_COLIBRI_module.sql

prompt ============================================================
prompt == 7) Recompile any invalid klb_ package (resolve cross-deps)
prompt ============================================================
begin
  for pass in 1 .. 2 loop
    for c in (select object_name, object_type from user_objects
               where object_name like 'KLB%'
                 and object_type in ('PACKAGE','PACKAGE BODY')
                 and status = 'INVALID') loop
      begin
        if c.object_type = 'PACKAGE' then
          execute immediate 'alter package ' || c.object_name || ' compile';
        else
          execute immediate 'alter package ' || c.object_name || ' compile body';
        end if;
      exception when others then null;
      end;
    end loop;
  end loop;
end;
/

prompt ============================================================
prompt == 8) Setup prerequisites (7 responsibilities + khadim_dev)
prompt ============================================================
@@setup/KLB_SETUP_PREREQUISITES.sql

prompt ============================================================
prompt == 9) Seed the dispatcher registry + modules catalogue
prompt ============================================================
@@setup/KLB_API_REGISTRY_SEED.sql
@@setup/KLB_MODULE_SEED.sql
@@setup/KLB_MODULE_PROTO_TEXTS.sql
@@setup/KLB_LEGISLATION_SEED.sql
@@setup/KLB_POPAY_CONTACT_SEED.sql
@@setup/KLB_PREFERENCE_SEED.sql
-- (per-legislation rows are managed manually; see setup/KLB_MODULE_LEG_SN_SEED.sql for an example)

prompt ============================================================
prompt == 10) Verification
prompt ============================================================
select object_name, object_type, status
  from user_objects
 where object_name like 'KLB%'
 order by decode(status,'INVALID',0,1), object_type, object_name;
