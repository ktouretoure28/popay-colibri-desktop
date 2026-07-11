--------------------------------------------------------------------------------
-- Script : KLB_POPAY_CONTACT_SEED.sql
-- Theme  : Popay contacts per legislation (Colibri Desktop). Idempotent.
--          Run with @file (UTF-8 accents). DML via TAPI.
--------------------------------------------------------------------------------
set define off
set serveroutput on
declare
  procedure ins(p_leg varchar2, p_type varchar2, p_role varchar2, p_name varchar2,
                p_email varchar2, p_phone varchar2, p_alabel varchar2, p_aicon varchar2,
                p_init varchar2, p_accent varchar2, p_icon varchar2, p_ord number) is
    l_row klb_popay_contact_t%rowtype; l_id number; l_cnt pls_integer;
  begin
    select count(*) into l_cnt from klb_popay_contact_t
     where legislation = p_leg and contact_type = p_type;
    if l_cnt = 0 then
      l_row.legislation := p_leg; l_row.contact_type := p_type; l_row.role_label := p_role;
      l_row.name := p_name; l_row.email := p_email; l_row.phone := p_phone;
      l_row.action_label := p_alabel; l_row.action_icon := p_aicon;
      l_row.initials := p_init; l_row.accent := p_accent; l_row.icon := p_icon;
      l_row.display_order := p_ord; l_row.active_flag := 'Y';
      l_id := klb_popay_contact_tapi.create_row(p_row => l_row);
      dbms_output.put_line('[klb-popay-contact] ' || p_leg || '/' || p_type);
    end if;
  end ins;
begin
  -- Senegal
  ins('SN', 'ACCOUNT_MANAGER', 'Account manager', 'Awa Diop', 'awa.diop@popay.com',
      '+221 33 800 00 01', 'Réserver un point de suivi', 'fa-calendar', 'AD', '#7D326D', null, 1);
  ins('SN', 'SUPPORT', 'Support Popay', 'Équipe support Sénégal', 'support.sn@popay.com',
      '+221 33 800 00 09', 'Ouvrir un ticket', 'fa-life-ring', null, null, 'fa-headset', 2);
  -- Morocco
  ins('MA', 'ACCOUNT_MANAGER', 'Account manager', 'Youssef Alami', 'youssef.alami@popay.com',
      '+212 5 22 00 00 01', 'Réserver un point de suivi', 'fa-calendar', 'YA', '#2A7D8C', null, 1);
  ins('MA', 'SUPPORT', 'Support Popay', 'Équipe support Maroc', 'support.ma@popay.com',
      '+212 5 22 00 00 09', 'Ouvrir un ticket', 'fa-life-ring', null, null, 'fa-headset', 2);
  -- Fallback
  ins('DEFAULT', 'ACCOUNT_MANAGER', 'Account manager', 'Julie Vermeulen', 'julie.vermeulen@popay.com',
      '+32 2 555 01 22', 'Réserver un point de suivi', 'fa-calendar', 'JV', '#7D326D', null, 1);
  ins('DEFAULT', 'SUPPORT', 'Support Popay', 'Équipe support', 'support@popay.com',
      '+32 2 555 09 00', 'Ouvrir un ticket', 'fa-life-ring', null, null, 'fa-headset', 2);
  commit;
  dbms_output.put_line('[klb-popay-contact] seed done.');
end;
/
