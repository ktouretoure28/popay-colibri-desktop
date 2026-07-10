--------------------------------------------------------------------------------
-- Table : KLB_ONB_TASK_T
-- Theme  : Onboarding - guided first-payroll tasks (6 tasks, 3-screen wizard)
-- Role   : Tracks the 6 guided tasks per instance. DML via KLB_ONB_TASK_TAPI.
--          task_code: PAY_ELEMENTS / EMPLOYEES / PAY_CALENDAR / PAY_DETAILS /
--          TAX_SOCIAL / APPROVAL.
--------------------------------------------------------------------------------
create table klb_onb_task_t (
    onb_task_id       number primary key
  , instance_id       number not null                    -- klb_instance_t.instance_id
  , task_code         varchar2(32) not null
  , status            varchar2(16) default 'TODO'         -- TODO / IN_PROGRESS / READY
  , current_screen    number default 1                    -- 1..3
  , payload           clob                                -- saved answers (JSON)
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
  , constraint klb_onb_task_uk unique (instance_id, task_code)
  , constraint klb_onb_task_payload_ck check (payload is null or payload is json)
  , constraint klb_onb_task_status_ck  check (status in ('TODO','IN_PROGRESS','READY'))
);

comment on table  klb_onb_task_t           is 'Colibri Desktop - guided first-payroll onboarding tasks';
comment on column klb_onb_task_t.status    is 'TODO / IN_PROGRESS / READY';
