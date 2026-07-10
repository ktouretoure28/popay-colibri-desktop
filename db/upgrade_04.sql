--------------------------------------------------------------------------------
-- upgrade_04.sql — Invoices: payment recording + overdue demo + SN rows removal.
-- * klb_invoice_t: paid_date / pay_method / pay_ref columns (+ TAPI regen)
-- * klb_billing_pkg: pay_invoice (CZ_INVOICE_PAY) + payment fields in get_invoice
-- * dispatcher route + registry entry
-- * seed_demo now creates PAID / OVERDUE / DUE invoices
-- * removes the SN legislation rows (user testing choice)
-- Run as ktoure[brutus_prod] on DEV. Idempotent-safe.
--------------------------------------------------------------------------------
set define off
set serveroutput on

prompt == Invoice payment columns (guarded) ==
declare
begin
  execute immediate 'alter table klb_invoice_t add (paid_date date, pay_method varchar2(32), pay_ref varchar2(256))';
  dbms_output.put_line('[inv] payment columns added');
exception when others then
  if sqlcode = -1430 then dbms_output.put_line('[inv] columns already there'); else raise; end if;
end;
/

prompt == Regenerate KLB_INVOICE_TAPI ==
begin
  util.om_tapigen.compile_api(p_table_name => 'KLB_INVOICE_T', p_api_name => 'KLB_INVOICE_TAPI',
      p_sequence_name => 'KLB_INVOICE_SEQ', p_row_version_column_mapping => 'lock_number');
end;
/

prompt == Packages ==
@@packages/KLB_BILLING_PKG.sql
@@packages/KLB_ONBOARDING_PKG.pkb
@@packages/KLB_DISPATCH_PKG.sql

prompt == Registry (adds CZ_INVOICE_PAY) ==
@@setup/KLB_API_REGISTRY_SEED.sql

prompt == Remove SN legislation rows (kept out on purpose) ==
begin
  delete from klb_module_leg_t where legislation = 'SN';
  commit;
  dbms_output.put_line('[sn] legislation rows removed: catalogue back to defaults');
end;
/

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
