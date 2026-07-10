--------------------------------------------------------------------------------
-- Table : KLB_MODULE_LEG_T
-- Theme  : Client Zone - per-legislation module pricing / exclusions
-- Role   : Parallel table to KLB_MODULE_T, one row per (module, legislation):
--            * price      : legislation price — WINS over the module default
--                           price when present (null = keep default);
--            * excluded_flag='Y' : the module is NOT offered for companies of
--                           this legislation (hidden from the catalogue).
--          DML via KLB_MODULE_LEG_TAPI.
--------------------------------------------------------------------------------
create table klb_module_leg_t (
    module_leg_id     number primary key
  , module_id         number not null                    -- klb_module_t.module_id
  , legislation       varchar2(32) not null              -- legislation code (e.g. SN, MA)
  , price             number(10,2)                       -- override price (null = default)
  , excluded_flag     varchar2(1) default 'N'            -- Y = module hidden for this legislation
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
  , constraint klb_module_leg_uk unique (module_id, legislation)
  , constraint klb_module_leg_excl_ck check (excluded_flag in ('Y','N'))
);
comment on table  klb_module_leg_t              is 'Colibri Desktop - per-legislation module price overrides & exclusions';
comment on column klb_module_leg_t.price        is 'Legislation price; wins over klb_module_t.price when not null';
comment on column klb_module_leg_t.excluded_flag is 'Y = module not offered to companies of this legislation';
