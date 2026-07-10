--------------------------------------------------------------------------------
-- Table : KLB_AUTHENTICATION_T
-- Theme  : Authentication (Colibri Desktop)
-- Role   : Trace of authentication attempts + account-lockout + 2FA support.
--          auth_id is the JWT "sub" claim. On success the resolved company and
--          base responsibility ([COLIBRI]) are memorised.
--          Popay standard audit columns (create_by / last_update_by /
--          lock_number) so the generated KLB_AUTHENTICATION_TAPI is house-style.
--          All DML on this table goes through KLB_AUTHENTICATION_TAPI.
--------------------------------------------------------------------------------
create table klb_authentication_t (
    auth_id           number primary key
  , user_name         varchar2(512)                   -- login e-mail (wwv_flow_users.user_name)
  , user_id           number                          -- wwv_flow_users.user_id
  , comp_id           number                          -- per_companies.comp_id (on success)
  , comp_name         varchar2(512)                   -- per_companies.comp_name (on success)
  , resp_id           number                          -- base responsibility id ([COLIBRI])
  , resp_name         varchar2(256)                   -- base responsibility name ([COLIBRI])
  , remote_ip_addr    varchar2(256)
  , auth_status       varchar2(32)                    -- PENDING / MFA / OK / ERR / LOCKED / FORBIDDEN
  , mfa_state         varchar2(32)                    -- null / PENDING_OTP / VERIFIED
  , otp_hash          varchar2(256)                   -- hashed 6-digit OTP (never plaintext)
  , otp_expiry        date
  , otp_attempts      number default 0
  , err_msg           varchar2(4000)
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
);

create index klb_auth_user_idx
    on klb_authentication_t (upper(user_name), creation_date);

comment on table  klb_authentication_t             is 'Colibri Desktop - authentication trace';
comment on column klb_authentication_t.auth_status is 'PENDING / MFA / OK / ERR / LOCKED / FORBIDDEN';
comment on column klb_authentication_t.resp_name   is 'Base access responsibility ([COLIBRI])';
comment on column klb_authentication_t.lock_number is 'Optimistic-lock row version (OM_TAPIGEN)';
