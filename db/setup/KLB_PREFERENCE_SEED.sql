--------------------------------------------------------------------------------
-- Script : KLB_PREFERENCE_SEED.sql
-- Theme  : Colibri Desktop - user preference for the default company
-- Role   : Defines the Popay preference KLB_DEFAULT_COMPANY (type N = number,
--          hierarchy USER_ID) used to store each user's default company (comp_id)
--          for the multi-company client zone. Additive only (new PREF_CODE via
--          the sanctioned A0_PREFERENCES_API). Idempotent: skips if it exists.
--          Read  : a0_preferences_pkg.get_active_prefs_number('KLB_DEFAULT_COMPANY', p_user_id => ...)
--          Write : a0_preferences_pkg.set_preference('KLB_DEFAULT_COMPANY', p_user_id => ..., p_prefs_value => to_char(comp_id))
--------------------------------------------------------------------------------
set define off
set serveroutput on
declare
  l_cnt pls_integer;
  l_id  number;
begin
  select count(*) into l_cnt from a0_preferences where pref_code = 'KLB_DEFAULT_COMPANY';
  if l_cnt = 0 then
    l_id := a0_preferences_api.create_row(
              p_pref_id        => a0_preferences_seq.nextval
            , p_pref_name      => 'Colibri default company'
            , p_pref_code      => 'KLB_DEFAULT_COMPANY'
            , p_pref_type      => 'N'                       -- numeric (comp_id)
            , p_pref_active    => 'Y'
            , p_pref_desc      => 'Default company (comp_id) chosen by the user in Colibri Desktop'
            , p_pref_hierarchy => 'USER_ID');               -- per-user preference
    commit;
    dbms_output.put_line('[klb-pref] KLB_DEFAULT_COMPANY created (pref_id=' || l_id || ')');
  else
    dbms_output.put_line('[klb-pref] KLB_DEFAULT_COMPANY already present');
  end if;

  -- Per-user personalisation override (accent/font/textsize JSON). Wins over the
  -- company settings for this user. Read/write via a0_preferences_pkg.
  select count(*) into l_cnt from a0_preferences where pref_code = 'KLB_USER_THEME';
  if l_cnt = 0 then
    l_id := a0_preferences_api.create_row(
              p_pref_id        => a0_preferences_seq.nextval
            , p_pref_name      => 'Colibri user personalisation'
            , p_pref_code      => 'KLB_USER_THEME'
            , p_pref_type      => 'V'                       -- varchar (small JSON)
            , p_pref_active    => 'Y'
            , p_pref_desc      => 'Per-user Colibri look override (accent/font/textsize JSON)'
            , p_pref_hierarchy => 'USER_ID');
    commit;
    dbms_output.put_line('[klb-pref] KLB_USER_THEME created (pref_id=' || l_id || ')');
  else
    dbms_output.put_line('[klb-pref] KLB_USER_THEME already present');
  end if;
end;
/
