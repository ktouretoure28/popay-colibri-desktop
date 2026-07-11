--------------------------------------------------------------------------------
-- Table : KLB_POPAY_CONTACT_T
-- Theme  : Client Zone - Popay-side contacts shown to the customer, per legislation
-- Role   : The "Vos contacts Popay" cards (Account manager, Support, …) depend on
--          the company's legislation. One row per (legislation, contact_type).
--          Use legislation='DEFAULT' as the fallback when a legislation has no row.
--          DML via KLB_POPAY_CONTACT_TAPI.
--------------------------------------------------------------------------------
create table klb_popay_contact_t (
    popay_contact_id  number primary key
  , legislation       varchar2(32) not null              -- SN / MA / DEFAULT
  , contact_type      varchar2(24) not null              -- ACCOUNT_MANAGER / SUPPORT
  , role_label        varchar2(128)                      -- "Account manager" / "Support Popay"
  , name              varchar2(256)
  , email             varchar2(256)
  , phone             varchar2(64)
  , action_label      varchar2(128)                      -- "Réserver un point de suivi" / "Ouvrir un ticket"
  , action_icon       varchar2(64)                       -- fa-calendar / fa-life-ring
  , initials          varchar2(8)                        -- avatar initials (account manager)
  , accent            varchar2(16)                       -- avatar colour (#7D326D)
  , icon              varchar2(64)                       -- card icon (fa-headset) when no avatar
  , display_order     number
  , active_flag       varchar2(1) default 'Y'
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
  , constraint klb_popay_contact_uk unique (legislation, contact_type)
);
comment on table klb_popay_contact_t is 'Colibri Desktop - Popay contacts shown to the customer, per legislation';
