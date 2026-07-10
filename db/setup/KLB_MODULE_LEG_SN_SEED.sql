--------------------------------------------------------------------------------
-- Script : KLB_MODULE_LEG_SN_SEED.sql
-- Theme  : Legislation rows for Senegal (SN) — Colibri Desktop
-- Role   : Creates one KLB_MODULE_LEG_T row per active module/option for the
--          SN legislation: not excluded, SN price = the module default price
--          (adjust per line afterwards if SN pricing differs). Idempotent
--          (skips modules that already have an SN row). DML via TAPI.
--------------------------------------------------------------------------------
set serveroutput on
declare
  l_row klb_module_leg_t%rowtype;
  l_id  number;
  l_n   pls_integer := 0;
begin
  for m in (
    select m.module_id, m.module_code, m.price
      from klb_module_t m
     where nvl(m.active_flag, 'Y') = 'Y'
       and not exists (select 1 from klb_module_leg_t ml
                        where ml.module_id = m.module_id and ml.legislation = 'SN')
     order by m.display_order
  ) loop
    l_row := null;
    l_row.module_id     := m.module_id;
    l_row.legislation   := 'SN';
    l_row.price         := m.price;      -- SN price = default (null for core/included)
    l_row.excluded_flag := 'N';
    l_id := klb_module_leg_tapi.create_row(p_row => l_row);
    l_n := l_n + 1;
    dbms_output.put_line('[klb-modules-sn] SN row created for ' || m.module_code
                         || ' (price=' || nvl(to_char(m.price), 'inclus') || ')');
  end loop;
  commit;
  dbms_output.put_line('[klb-modules-sn] done — ' || l_n || ' row(s) created.');
end;
/

-- SN exclusions: Performance (PERFORM) and Stockage étendu (EXTRA_STORAGE)
-- are not offered to Senegalese companies. Idempotent (via TAPI).
declare
  l_row klb_module_leg_t%rowtype;
begin
  for m in (select ml.module_leg_id
              from klb_module_leg_t ml join klb_module_t mo on mo.module_id = ml.module_id
             where ml.legislation = 'SN'
               and mo.module_code in ('PERFORM', 'EXTRA_STORAGE')
               and ml.excluded_flag <> 'Y') loop
    l_row := klb_module_leg_tapi.read_row(p_module_leg_id => m.module_leg_id);
    l_row.excluded_flag := 'Y';
    klb_module_leg_tapi.update_row(p_row => l_row);
  end loop;
  commit;
  dbms_output.put_line('[klb-modules-sn] SN exclusions ensured (PERFORM, EXTRA_STORAGE).');
end;
/
