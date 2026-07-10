--------------------------------------------------------------------------------
-- Package : KLB_ONBOARDING_PKG  (specification)
-- Theme   : Onboarding / "Essayer Colibri" (Colibri Desktop) — PUBLIC dispatcher
-- Role    : Backs the welcome + 6-step wizard + provisioning + guided-task seed.
--           All procedures are routed by the PUBLIC dispatcher (no JWT / no user
--           session) and share the uniform signature
--             (p_params clob, p_status out varchar2, p_message out varchar2).
--           create_instance opens the ADMIN Popay session itself (provisioning),
--           calls the Popay creation APIs, records the instance and grants the
--           base [COLIBRI] + [COLIBRI][APPADMIN] responsibilities to the creator.
--           All klb_ DML goes through the generated TAPIs.
--------------------------------------------------------------------------------
create or replace package klb_onboarding_pkg as
  procedure save_draft       (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure get_draft        (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure list_legislations(p_params clob, p_status out varchar2, p_message out varchar2);
  procedure list_salary_grids(p_params clob, p_status out varchar2, p_message out varchar2);
  procedure list_plans       (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure check_space      (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure create_instance  (p_params clob, p_status out varchar2, p_message out varchar2);
end klb_onboarding_pkg;
/
