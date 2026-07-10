--------------------------------------------------------------------------------
-- Table : KLB_CONTACT_T
-- Theme  : Client Zone - customer key contacts (Colibri Desktop)
-- Role   : The client's own key contacts (technical / procurement / contract /
--          responsible). One row per (instance, contact_code). DML via TAPI.
--------------------------------------------------------------------------------
create table klb_contact_t (
    contact_id        number primary key
  , instance_id       number not null
  , contact_code      varchar2(32) not null             -- technical/procurement/contract/responsible
  , name              varchar2(256)
  , email             varchar2(512)
  , phone             varchar2(64)
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
  , constraint klb_contact_uk unique (instance_id, contact_code)
);
comment on table klb_contact_t is 'Colibri Desktop - Client Zone key contacts';
