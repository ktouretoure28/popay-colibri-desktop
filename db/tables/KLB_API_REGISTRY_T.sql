--------------------------------------------------------------------------------
-- Table : KLB_API_REGISTRY_T
-- Theme  : Dispatcher security registry (Colibri Desktop)
-- Role   : Declares, for every dispatcher procedure, WHICH dispatcher may run it
--          and WHICH responsibilities are allowed. The mechanism:
--            * dispatcher='PUBLIC'  -> klb_public_dispatch_pkg (no JWT, no session)
--            * dispatcher='SECURED' -> klb_dispatch_pkg (JWT + resp check + session)
--          allowed_resps: CSV of responsibility names authorised for a SECURED
--          procedure; NULL means any authenticated [COLIBRI] user. Ignored for
--          PUBLIC rows. Each dispatcher also refuses a procedure whose row is not
--          of its own type (defense in depth). DML via KLB_API_REGISTRY_TAPI.
--------------------------------------------------------------------------------
create table klb_api_registry_t (
    procedure_name    varchar2(100) primary key
  , dispatcher        varchar2(16) not null              -- PUBLIC / SECURED
  , allowed_resps     varchar2(1000)                     -- CSV of responsibility names (SECURED); null = any [COLIBRI]
  , description       varchar2(400)
  , active_flag       varchar2(1) default 'Y'
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
  , constraint klb_api_reg_disp_ck   check (dispatcher in ('PUBLIC','SECURED'))
  , constraint klb_api_reg_active_ck check (active_flag in ('Y','N'))
);

comment on table  klb_api_registry_t              is 'Colibri Desktop - dispatcher API registry (routing + authorisation)';
comment on column klb_api_registry_t.dispatcher   is 'PUBLIC (no control) / SECURED (JWT + responsibility + session)';
comment on column klb_api_registry_t.allowed_resps is 'CSV of allowed responsibility names for a SECURED API; null = any [COLIBRI] user';
