--------------------------------------------------------------------------------
-- Table : KLB_ONBOARDING_DRAFT_T
-- Theme  : Onboarding wizard - server-side draft ("Save & resume later")
-- Role   : Persists the 6-step wizard (JSON payload) so a prospect can resume.
--          Pre-auth (no company yet). DML via KLB_ONBOARDING_DRAFT_TAPI.
--------------------------------------------------------------------------------
create table klb_onboarding_draft_t (
    draft_id          number primary key
  , draft_token       varchar2(64) not null            -- opaque resume token
  , email             varchar2(512)                     -- admin e-mail (resume key)
  , lang              varchar2(2) default 'fr'          -- 'fr' | 'en'
  , current_step      number default 1                  -- 1..6
  , space_identifier  varchar2(128)                     -- generated space slug
  , payload           clob                              -- full wizard JSON
  , status            varchar2(32) default 'DRAFT'      -- DRAFT / SUBMITTED / ABANDONED
  , instance_id       number                            -- klb_instance_t.instance_id once created
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
  , constraint klb_onb_draft_token_uk unique (draft_token)
  , constraint klb_onb_draft_payload_ck check (payload is null or payload is json)
);

create index klb_onb_draft_email_idx on klb_onboarding_draft_t (upper(email));

comment on table  klb_onboarding_draft_t             is 'Colibri Desktop - onboarding wizard drafts';
comment on column klb_onboarding_draft_t.payload     is 'Full wizard JSON (steps 1..6), password excluded';
comment on column klb_onboarding_draft_t.lock_number is 'Optimistic-lock row version (OM_TAPIGEN)';
