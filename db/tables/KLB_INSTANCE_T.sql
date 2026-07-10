--------------------------------------------------------------------------------
-- Table : KLB_INSTANCE_T
-- Theme  : Onboarding - the created Colibri instance
-- Role   : One row per provisioned customer instance. comp_id is NOT NULL and
--          UNIQUE: a company has at most one Colibri Desktop instance. The user,
--          payroll and responsibilities are NOT stored here (re-derived from
--          comp_id / Popay security when needed). Provisioning FAILURES are
--          logged in KLB_PROVISION_ERROR_T, so this table only holds real
--          instances. DML via KLB_INSTANCE_TAPI.
--------------------------------------------------------------------------------
create table klb_instance_t (
    instance_id        number primary key
  , space_identifier   varchar2(128) not null
  , comp_id            number        not null            -- per_companies.comp_id (unique)
  , first_name         varchar2(256)
  , last_name          varchar2(256)
  , email              varchar2(512) not null            -- admin login
  , phone              varchar2(64)
  , job_title          varchar2(256)
  , company_name       varchar2(512)
  , company_desc       varchar2(4000)
  , registration_no    varchar2(128)
  , address            varchar2(1000)
  , sector             varchar2(256)
  , headcount          varchar2(64)
  , legislation        varchar2(32)
  , scal_tab_id        number
  , auth_method        varchar2(32)                      -- PASSWORD / SSO_ENTRA / SSO_GOOGLE / SAML
  , access_mode        varchar2(32)                      -- SELF / EMPLOYEE_PORTAL
  , plan_code          varchar2(32)                      -- STARTER / SCALEUP
  , billing_cycle      varchar2(16)                      -- MONTHLY / YEARLY
  , licences           number
  , contract_accepted  varchar2(1) default 'N'
  , status             varchar2(32) default 'ACTIVE'     -- ACTIVE / SUSPENDED
  , create_by          varchar2(256)
  , creation_date      date default sysdate
  , last_update_by     varchar2(256)
  , last_update_date   date default sysdate
  , lock_number        number default 1
  , constraint klb_instance_comp_uk  unique (comp_id)
  , constraint klb_instance_space_uk unique (space_identifier)
);

comment on table  klb_instance_t                  is 'Colibri Desktop - provisioned customer instances (1 per company)';
comment on column klb_instance_t.comp_id          is 'per_companies.comp_id - NOT NULL and unique (one instance per company)';
comment on column klb_instance_t.status           is 'ACTIVE / SUSPENDED (provisioning errors -> KLB_PROVISION_ERROR_T)';
comment on column klb_instance_t.lock_number      is 'Optimistic-lock row version (OM_TAPIGEN)';
