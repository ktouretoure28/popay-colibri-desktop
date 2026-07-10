--------------------------------------------------------------------------------
-- Table : KLB_LEGISLATION_T
-- Theme  : Covered legislations (Colibri Desktop)
-- Role   : The legislations Colibri actually supports. The onboarding country
--          LOV (ONB_LEGISLATIONS) only returns ACTIVE rows of this table, and
--          create_instance rejects any legislation not covered. Labels come
--          from the LEGISLATION sys_lookup (language-aware) with name as
--          fallback. DML via KLB_LEGISLATION_TAPI.
--------------------------------------------------------------------------------
create table klb_legislation_t (
    legislation_id    number primary key
  , legislation       varchar2(32) not null              -- code (matches sys_lookup LEGISLATION)
  , name              varchar2(256)                      -- fallback label
  , display_order     number
  , active_flag       varchar2(1) default 'Y'
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
  , constraint klb_legislation_uk unique (legislation)
  , constraint klb_legislation_act_ck check (active_flag in ('Y','N'))
);
comment on table  klb_legislation_t             is 'Colibri Desktop - covered legislations (onboarding LOV + server-side check)';
comment on column klb_legislation_t.legislation is 'Legislation code, matches sys_lookups LEGISLATION codes';
