--------------------------------------------------------------------------------
-- Table : KLB_SETTING_T
-- Theme  : Client Zone - account settings & module configuration (Colibri Desktop)
-- Role   : One row per instance holding the settings + module-config as a JSON
--          payload (localisation, personalisation, notifications, module config
--          tree values). Flexible: the shape can evolve without DDL. DML via TAPI.
--------------------------------------------------------------------------------
create table klb_setting_t (
    setting_id        number primary key
  , instance_id       number not null
  , payload           clob                              -- settings + module_config JSON
  , create_by         varchar2(256)
  , creation_date     date default sysdate
  , last_update_by    varchar2(256)
  , last_update_date  date default sysdate
  , lock_number       number default 1
  , constraint klb_setting_inst_uk unique (instance_id)
  , constraint klb_setting_payload_ck check (payload is null or payload is json)
);
comment on table klb_setting_t is 'Colibri Desktop - Client Zone settings & module config (JSON)';
