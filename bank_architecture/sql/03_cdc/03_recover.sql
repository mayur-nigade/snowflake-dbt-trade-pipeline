CREATE OR REPLACE PROCEDURE OPS.CONTROL.SP_RECOVER_STREAM(P_ENTITY STRING)
RETURNS STRING LANGUAGE SQL EXECUTE AS OWNER AS
$$
DECLARE
  dyn_sql STRING; strm STRING; raw STRING; grp STRING; bmode STRING; from_ts TIMESTAMP_NTZ; token STRING DEFAULT UUID_STRING();
  lock_busy EXCEPTION (-20003, 'group lock busy');
BEGIN
  SELECT stream_name, raw_table, schedule_group,batch_mode INTO :strm, :raw, :grp,:bmode
    FROM OPS.CONTROL.CDC_TABLE_CONFIG WHERE entity = :P_ENTITY;
  UPDATE OPS.CONTROL.ENTITY_LOCK SET locked_by = :token, lock_owner = 'RECOVERY', locked_at = SYSDATE()
   WHERE lock_name = :grp AND locked_by IS NULL;
  IF (SQLROWCOUNT = 0) THEN RAISE lock_busy; END IF;

  -- 1. a stale stream cannot be repaired; recreate it so it tracks changes from now on
  dyn_sql := 'CREATE OR REPLACE STREAM ' || strm || ' ON TABLE ' || raw || ' APPEND_ONLY = TRUE';
  EXECUTE IMMEDIATE :dyn_sql;
  -- 2. replay every RAW row loaded after the last successful merge (1 hour margin); overlaps are no-ops
  SELECT COALESCE(DATEADD(hour, -1, MAX(max_raw_load_ts)), '1900-01-01'::TIMESTAMP_NTZ) INTO :from_ts
    FROM OPS.MONITOR.MERGE_RUN_LOG WHERE entity = :P_ENTITY AND status = 'SUCCESS';
  IF (bmode='FILE') THEN CALL OPS.CONTROL.SP_CDC_MERGE(:P_ENTITY,:token,'FILE'); ELSE CALL OPS.CONTROL.SP_CDC_MERGE(:P_ENTITY,:token,'RAW_REPLAY',:from_ts); END IF;
  UPDATE OPS.CONTROL.ENTITY_LOCK SET locked_by = NULL, lock_owner = NULL WHERE lock_name = :grp AND locked_by = :token;
  RETURN 'RECOVERED FROM ' || TO_VARCHAR(from_ts);
EXCEPTION
  WHEN OTHER THEN
    UPDATE OPS.CONTROL.ENTITY_LOCK SET locked_by = NULL, lock_owner = NULL WHERE lock_name = :grp AND locked_by = :token;
    RAISE;
END;
$$;
