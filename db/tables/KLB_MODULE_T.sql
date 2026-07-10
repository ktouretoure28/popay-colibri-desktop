--------------------------------------------------------------------------------
-- Table : KLB_MODULE_T
-- Theme  : Client Zone - modules & account options catalogue (Colibri Desktop)
-- Role   : One row per module / account option shown on "Options & add-ons".
--          PRICE is the DEFAULT monthly price; per-legislation overrides and
--          exclusions live in KLB_MODULE_LEG_T (the legislation price wins when
--          it exists; an excluded module is hidden for companies of that
--          legislation). core_flag='Y' = included in the plan, always active.
--          DML via KLB_MODULE_TAPI.
--------------------------------------------------------------------------------
create table klb_module_t (
    module_id         number primary key
  , module_code       varchar2(32) not null
  , module_type       varchar2(16) default 'MODULE'      -- MODULE / OPTION (options du compte)
  , name              varchar2(256)
  , description       varchar2(1000)
  , icon              varchar2(64)                       -- FontAwesome class (fa-xxx)
  , core_flag         varchar2(1) default 'N'            -- Y = included, always on
  , price             number(10,2)                       -- default monthly price (null = included)
  , display_order     number
  , features          varchar2(1000)                     -- '|'-separated "Inclut par défaut" chips
  , active_flag       varchar2(1) default 'Y'
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
  , constraint klb_module_code_uk unique (module_code)
  , constraint klb_module_type_ck check (module_type in ('MODULE','OPTION'))
);
comment on table  klb_module_t       is 'Colibri Desktop - modules & account options catalogue';
comment on column klb_module_t.price is 'Default monthly price; overridden by KLB_MODULE_LEG_T when a legislation price exists';
