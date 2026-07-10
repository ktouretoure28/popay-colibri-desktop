--------------------------------------------------------------------------------
-- Table : KLB_PWD_RESET_T
-- Theme  : Password reset with verification (Colibri Desktop)
-- Role   : Backs the public "forgot password" flow: reset_request stores a hashed
--          verification code + expiry; reset_verify checks it before changing the
--          password (via Popay MANAGE_PASSWD). The code is NEVER stored in clear.
--          DML via KLB_PWD_RESET_TAPI.
--------------------------------------------------------------------------------
create table klb_pwd_reset_t (
    pwd_reset_id      number primary key
  , reset_token       varchar2(64) not null              -- opaque token handed to the client
  , email             varchar2(512) not null
  , code_hash         varchar2(256)                      -- SHA-256 of (code:reset_id)
  , expiry            date
  , attempts          number default 0
  , status            varchar2(16) default 'PENDING'     -- PENDING / VERIFIED / EXPIRED / CANCELLED
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
  , constraint klb_pwd_reset_token_uk unique (reset_token)
  , constraint klb_pwd_reset_status_ck check (status in ('PENDING','VERIFIED','EXPIRED','CANCELLED'))
);

create index klb_pwd_reset_email_idx on klb_pwd_reset_t (upper(email), creation_date);

comment on table  klb_pwd_reset_t           is 'Colibri Desktop - password reset challenges';
comment on column klb_pwd_reset_t.code_hash is 'Hashed verification code (never plaintext)';
