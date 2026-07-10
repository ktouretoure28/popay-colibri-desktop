--------------------------------------------------------------------------------
-- Table : KLB_PROVISION_ERROR_T
-- Theme  : Onboarding - provisioning failures log
-- Role   : Failed create-instance attempts are recorded here (autonomous), so
--          KLB_INSTANCE_T only ever holds real, successful instances (its comp_id
--          stays NOT NULL + unique). DML via KLB_PROVISION_ERROR_TAPI.
--------------------------------------------------------------------------------
create table klb_provision_error_t (
    error_id          number primary key
  , email             varchar2(512)
  , company_name      varchar2(512)
  , space_identifier  varchar2(128)
  , err_msg           varchar2(4000)
  , err_backtrace     clob
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
);

comment on table klb_provision_error_t is 'Colibri Desktop - onboarding provisioning failures';
