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

  procedure get_session (p_params clob, p_status out varchar2, p_message out varchar2);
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
