CREATE OR REPLACE PROCEDURE OPS.DBT.SP_DBT_DECISION(P_RUN_GROUP STRING, P_MERGE_GROUP STRING, P_GRAPH_RUN STRING)
RETURNS STRING LANGUAGE SQL EXECUTE AS OWNER AS
$$
DECLARE merged TIMESTAMP_NTZ; published TIMESTAMP_NTZ; last_status STRING; decision STRING;
BEGIN
  SELECT MAX(merged_at) INTO :merged FROM OPS.MONITOR.MERGE_RUN_LOG
   WHERE schedule_group = :P_MERGE_GROUP AND status = 'SUCCESS' AND rows_read > 0;
  SELECT MAX(merge_hwm_published) INTO :published FROM OPS.DBT.RUN_GROUP_STATE WHERE run_group = :P_RUN_GROUP;
  SELECT MAX_BY(status, started_at) INTO :last_status FROM OPS.DBT.DBT_INVOCATION WHERE run_group = :P_RUN_GROUP;
  IF (COALESCE(merged, '1900-01-01'::TIMESTAMP_NTZ) <= COALESCE(published, '1900-01-01'::TIMESTAMP_NTZ)
      AND COALESCE(last_status, 'SUCCESS') = 'SUCCESS') THEN
    decision := 'SKIP_NO_CHANGE';          -- nothing new and the last run was green and published
  ELSE
    UPDATE OPS.CONTROL.ENTITY_LOCK
       SET locked_by = :P_GRAPH_RUN, lock_owner = :P_RUN_GROUP, locked_at = SYSDATE()
     WHERE lock_name = 'DBT_GOLD_BUILD'
       AND (locked_by IS NULL);
    decision := IFF(SQLROWCOUNT = 1, 'RUN_DBT', 'SKIP_LOCKED');     -- daily or month-end dbt is running
  END IF;
  MERGE INTO OPS.DBT.RUN_GROUP_STATE s USING (SELECT :P_RUN_GROUP AS rg) x ON s.run_group = x.rg
    WHEN MATCHED THEN UPDATE SET last_decision = :decision, last_decision_at = CURRENT_TIMESTAMP()
    WHEN NOT MATCHED THEN INSERT (run_group, last_decision, last_decision_at) VALUES (x.rg, :decision, CURRENT_TIMESTAMP());
  RETURN decision;
END;
$$;

-- daily and month-end graphs wait for the lock instead of skipping
CREATE OR REPLACE PROCEDURE OPS.DBT.SP_ACQUIRE_DBT_LOCK(P_RUN_GROUP STRING, P_GRAPH_RUN STRING, P_WAIT_SECONDS NUMBER)
RETURNS STRING LANGUAGE SQL EXECUTE AS OWNER AS
$$
DECLARE waited NUMBER DEFAULT 0; got NUMBER DEFAULT 0;
  lock_timeout EXCEPTION (-20011, 'dbt run lock not acquired in time');
BEGIN
  WHILE (got = 0 AND waited <= P_WAIT_SECONDS) DO
    UPDATE OPS.CONTROL.ENTITY_LOCK
       SET locked_by = :P_GRAPH_RUN, lock_owner = :P_RUN_GROUP, locked_at = SYSDATE()
     WHERE lock_name = 'DBT_GOLD_BUILD' AND (locked_by IS NULL);
    got := SQLROWCOUNT;
    IF (got = 0) THEN CALL SYSTEM$WAIT(60); waited := waited + 60; END IF;
  END WHILE;
  IF (got = 0) THEN RAISE lock_timeout; END IF;
  RETURN 'LOCKED';
END;
$$;
