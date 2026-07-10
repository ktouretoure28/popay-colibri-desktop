--------------------------------------------------------------------------------
-- Tables : Client Zone (Colibri Desktop)
-- Theme   : SaaS-account concepts with no existing Popay table (invoices,
--           options/add-ons, support tickets, GDPR data requests). Roles are NOT
--           stored here anymore: they are Popay responsibilities [COLIBRI][*].
--           All keyed to klb_instance_t.instance_id. DML via each table's TAPI.
--           Popay standard audit columns (create_by / last_update_by / lock_number).
--------------------------------------------------------------------------------

-- ── Invoices & payments (billing) ────────────────────────────────────────────
create table klb_invoice_t (
    invoice_id        number primary key
  , instance_id       number not null
  , invoice_number    varchar2(64) not null
  , issue_date        date
  , due_date          date
  , amount            number(14,2)
  , currency          varchar2(8) default 'EUR'
  , status            varchar2(16) default 'DUE'         -- DUE / PAID / OVERDUE / DRAFT
  , period_label      varchar2(64)
  , paid_date         date                               -- payment recorded on
  , pay_method        varchar2(32)                       -- CARD / SEPA / MOMO / WIRE
  , pay_ref           varchar2(256)                      -- masked reference (e.g. •••• 4242)
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
  , constraint klb_invoice_uk unique (instance_id, invoice_number)
  , constraint klb_invoice_status_ck check (status in ('DUE','PAID','OVERDUE','DRAFT'))
);
comment on table klb_invoice_t is 'Colibri Desktop - Client Zone invoices';

-- ── Options & add-ons ─────────────────────────────────────────────────────────
create table klb_option_t (
    option_id         number primary key
  , instance_id       number not null
  , option_code       varchar2(32) not null
  , enabled_flag      varchar2(1) default 'N'
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
  , constraint klb_option_uk unique (instance_id, option_code)
);
comment on table klb_option_t is 'Colibri Desktop - Client Zone options / add-ons';

-- ── Support tickets ────────────────────────────────────────────────────────────
create table klb_ticket_t (
    ticket_id         number primary key
  , instance_id       number not null
  , subject           varchar2(512)
  , body              clob
  , category          varchar2(64)
  , priority          varchar2(16) default 'NORMAL'      -- LOW / NORMAL / HIGH
  , status            varchar2(16) default 'OPEN'        -- OPEN / PENDING / CLOSED
  , created_by        varchar2(512)
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
  , constraint klb_ticket_status_ck check (status in ('OPEN','PENDING','CLOSED'))
);
comment on table klb_ticket_t is 'Colibri Desktop - Client Zone support tickets';

-- ── Data & privacy (GDPR requests) ──────────────────────────────────────────────
create table klb_data_request_t (
    data_request_id   number primary key
  , instance_id       number not null
  , request_type      varchar2(16) not null              -- EXPORT / DELETE
  , status            varchar2(16) default 'PENDING'     -- PENDING / PROCESSING / DONE / CANCELLED
  , reason            varchar2(4000)
  , requested_by      varchar2(512)
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
  , constraint klb_data_req_type_ck check (request_type in ('EXPORT','DELETE'))
);
comment on table klb_data_request_t is 'Colibri Desktop - Client Zone GDPR data requests';
