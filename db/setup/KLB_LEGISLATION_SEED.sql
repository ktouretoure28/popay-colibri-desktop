--------------------------------------------------------------------------------
-- Script : KLB_LEGISLATION_SEED.sql
-- Theme  : Covered legislations seed (Colibri Desktop)
-- Role   : Initial coverage = Senegal (SN) and Morocco (MA). Add more rows via
--          KLB_LEGISLATION_TAPI as coverage grows. Idempotent. Run with @file
--          (UTF-8 accents).
--------------------------------------------------------------------------------
set define off
set serveroutput on
declare
  procedure ins(p_code varchar2, p_name varchar2, p_ord number) is
    l_row klb_legislation_t%rowtype;
    l_id  number;
    l_cnt pls_integer;
  begin
    select count(*) into l_cnt from klb_legislation_t where legislation = p_code;
    if l_cnt = 0 then
      l_row.legislation   := p_code;
      l_row.name          := p_name;
      l_row.display_order := p_ord;
      l_row.active_flag   := 'Y';
      l_row.creation_date := trunc(sysdate);
      l_id := klb_legislation_tapi.create_row(p_row => l_row);
      dbms_output.put_line('[klb-leg] covered legislation added: ' || p_code || ' (' || p_name || ')');
    end if;
  end ins;
begin
  ins('SN', 'Sénégal', 1);
  ins('MA', 'Maroc', 2);
  commit;
  dbms_output.put_line('[klb-leg] seed done.');
end;
/
