--------------------------------------------------------------------------------
-- Package : KLB_CLIENTZONE_PKG  (specification)
-- Theme   : Client Zone - core & mixed sections (Colibri Desktop)
-- Role    : Backs the client portal via the SECURED dispatcher. Authorisation is
--           enforced by the dispatcher (registry + responsibilities), so these
--           procedures no longer gate themselves. They resolve the connected
--           company's instance and serve the data. DML via the generated TAPIs.
--           Uniform signature (p_params clob, p_status out, p_message out).
--------------------------------------------------------------------------------
create or replace package klb_clientzone_pkg as

  -- Instance of the connected company (klb_session_pkg.g_ctx_comp_id).
  -- Shared by the sibling Client Zone packages. Null if none.
  function current_instance_id return number;

  -- ── Multi-company helpers (used by the dispatcher) ──────────────────────
  -- Does the user hold the base [COLIBRI] responsibility on this company?
  function has_colibri(p_user_id number, p_comp_id number) return boolean;
  -- Any one company the user has [COLIBRI] on (for company-agnostic calls). Null if none.
  function first_company(p_user_id number) return number;
  -- The ACTIVE company: requested id if authorised, else the user's default
  -- preference if authorised, else the single company if only one, else null.
  function resolve_active_company(p_user_id number, p_req_comp_id number) return number;

  procedure get_session (p_params clob, p_status out varchar2, p_message out varchar2);

  -- Companies the connected user may operate on + roles per company + default.
  procedure get_my_companies    (p_params clob, p_status out varchar2, p_message out varchar2);
  -- Persist the user's default company (preference KLB_DEFAULT_COMPANY).
  procedure set_default_company (p_params clob, p_status out varchar2, p_message out varchar2);

  -- Popay contacts (account manager, support…) for the company's legislation.
  procedure get_popay_contacts  (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure get_overview(p_params clob, p_status out varchar2, p_message out varchar2);

  procedure get_company (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure save_company(p_params clob, p_status out varchar2, p_message out varchar2);

  procedure get_plan   (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure change_plan(p_params clob, p_status out varchar2, p_message out varchar2);

  procedure list_options (p_params clob, p_status out varchar2, p_message out varchar2);
  procedure toggle_option(p_params clob, p_status out varchar2, p_message out varchar2);

  procedure get_contract(p_params clob, p_status out varchar2, p_message out varchar2);

  procedure request_data_export(p_params clob, p_status out varchar2, p_message out varchar2);
  procedure request_data_delete(p_params clob, p_status out varchar2, p_message out varchar2);

end klb_clientzone_pkg;
/
