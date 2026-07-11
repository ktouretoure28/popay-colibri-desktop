--------------------------------------------------------------------------------
-- Package : KLB_SESSION_PKG  (specification)
-- Theme   : Application session / security context simulation (Colibri Desktop)
-- Role    : Simulates an application login by calling
--           SYS_UTILITIES_PKG.SET_SESSION_CONTEXT, so the Popay creation/business
--           APIs run with a proper user / company / responsibility context.
--           Used:
--             - for provisioning (onboarding): admin defaults below
--             - for operations: the connected user, his company and the
--               'Colibri' responsibility (pass the names explicitly)
--           Both date parameters (session date / app context date) use sysdate.
--------------------------------------------------------------------------------
create or replace package klb_session_pkg as

  -- Admin context defaults (provisioning / onboarding).
  g_admin_user           varchar2(256) := 'KHADIM_DEV';
  g_admin_company        varchar2(256) := 'Start Company';
  g_admin_responsibility varchar2(256) := 'Popay Super User';

  -- Populated by set_context with the LAST context applied (the connected
  -- user for dispatcher calls). Theme packages read these instead of guessing
  -- the Popay session-context getters.
  g_ctx_user_id   number;
  g_ctx_comp_id   number;
  g_ctx_user_name varchar2(256);
  g_ctx_comp_name varchar2(512);

  -- Resolves the given names to ids and sets the session context.
  -- Defaults to the admin context above.
  procedure set_context(
    p_user_name   varchar2 default g_admin_user
  , p_comp_name   varchar2 default g_admin_company
  , p_resp_name   varchar2 default g_admin_responsibility
  );

  -- Same, but the company is given by id (multi-company: the ACTIVE company is
  -- resolved as a comp_id, not a name). Populates g_ctx_comp_name from the id.
  procedure set_context_by_comp_id(
    p_user_name   varchar2
  , p_comp_id     number
  , p_resp_name   varchar2 default g_admin_responsibility
  );

end klb_session_pkg;
/
