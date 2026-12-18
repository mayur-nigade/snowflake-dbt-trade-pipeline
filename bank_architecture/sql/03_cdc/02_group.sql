CREATE OR REPLACE PROCEDURE OPS.CONTROL.SP_CDC_MERGE_GROUP(P_GROUP STRING)
RETURNS STRING LANGUAGE SQL EXECUTE AS OWNER AS
$$
DECLARE
  token STRING DEFAULT UUID_STRING(); got NUMBER DEFAULT 0; waited NUMBER DEFAULT 0;
  failed ARRAY DEFAULT ARRAY_CONSTRUCT(); has_data BOOLEAN;
  lock_busy    EXCEPTION (-20001, 'group lock busy for more than 10 minutes');
  merge_failed EXCEPTION (-20002, 'one or more entity merges failed; see MERGE_RUN_LOG');
BEGIN
  WHILE (got = 0 AND waited <= 600) DO                     -- archival may hold the lock briefly
    UPDATE OPS.CONTROL.ENTITY_LOCK SET locked_by = :token, lock_owner = 'CDC', locked_at = SYSDATE()
     WHERE lock_name = :P_GROUP AND (locked_by IS NULL);
    got := SQLROWCOUNT;
    IF (got = 0) THEN CALL SYSTEM$WAIT(60); waited := waited + 60; END IF;
  END WHILE;
  IF (got = 0) THEN RAISE lock_busy; END IF;

  LET rs RESULTSET := (SELECT entity, stream_name, batch_mode FROM OPS.CONTROL.CDC_TABLE_CONFIG
                        WHERE schedule_group = :P_GROUP AND is_active ORDER BY merge_order);
  LET c1 CURSOR FOR rs;
  FOR e IN c1 DO
    LET ent STRING := e.entity;
    LET sname STRING := e.stream_name;
    LET bmode STRING := e.batch_mode;
    BEGIN
      SELECT SYSTEM$STREAM_HAS_DATA(:sname) INTO :has_data;     -- also keeps an empty stream from going stale
      IF (has_data OR bmode = 'FILE') THEN
        CALL OPS.CONTROL.SP_CDC_MERGE(:ent, :token, :bmode);
      END IF;
      MERGE INTO OPS.MONITOR.MERGE_HEARTBEAT h USING (SELECT :ent AS entity) s ON h.entity = s.entity
        WHEN MATCHED THEN UPDATE SET last_run_at = SYSDATE(), last_success_at = SYSDATE()
        WHEN NOT MATCHED THEN INSERT (entity, schedule_group, last_run_at, last_success_at) VALUES (s.entity, :P_GROUP, SYSDATE(), SYSDATE());
    EXCEPTION
      WHEN OTHER THEN
        failed := ARRAY_APPEND(failed, ent);
        UPDATE OPS.MONITOR.MERGE_HEARTBEAT SET last_run_at = SYSDATE() WHERE entity = :ent;
    END;
  END FOR;

  UPDATE OPS.CONTROL.ENTITY_LOCK SET locked_by = NULL, lock_owner = NULL WHERE lock_name = :P_GROUP AND locked_by = :token;
  IF (ARRAY_SIZE(failed) > 0) THEN RAISE merge_failed; END IF;
  RETURN 'OK';
EXCEPTION
  WHEN OTHER THEN
    UPDATE OPS.CONTROL.ENTITY_LOCK SET locked_by = NULL, lock_owner = NULL WHERE lock_name = :P_GROUP AND locked_by = :token;
    RAISE;
END;
$$;
