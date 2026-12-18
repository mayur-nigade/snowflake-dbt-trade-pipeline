CREATE OR REPLACE PROCEDURE OPS.CONTROL.SP_ARCHIVE_GROUP(P_GROUP STRING)
RETURNS STRING LANGUAGE SQL EXECUTE AS OWNER AS
$$
DECLARE
  token STRING DEFAULT UUID_STRING(); run_id STRING DEFAULT UUID_STRING();
  old_wm DATE; new_wm DATE; months NUMBER; got NUMBER DEFAULT 0; waited NUMBER DEFAULT 0; bad NUMBER;
  lock_busy     EXCEPTION (-20030, 'group lock busy');
  verify_failed EXCEPTION (-20031, 'archive verification failed; nothing deleted from hot');
BEGIN
  IF (P_GROUP <> 'TRADES') THEN RETURN 'GROUP_NOT_ARCHIVED'; END IF;
  SELECT hot_from_date INTO :old_wm FROM OPS.CONTROL.ARCHIVE_WATERMARK WHERE wm_group = :P_GROUP;
  SELECT MAX(archive_months) INTO :months FROM OPS.CONTROL.CDC_TABLE_CONFIG WHERE schedule_group = :P_GROUP;
  new_wm := DATEADD(month, -months, CURRENT_DATE);
  IF (new_wm <= old_wm) THEN RETURN 'NOTHING_TO_ARCHIVE'; END IF;

  WHILE (got = 0 AND waited <= 900) DO                   -- wait for a running merge to finish
    UPDATE OPS.CONTROL.ENTITY_LOCK SET locked_by = :token, lock_owner = 'ARCHIVE', locked_at = SYSDATE()
     WHERE lock_name = :P_GROUP AND locked_by IS NULL;
    got := SQLROWCOUNT;
    IF (got = 0) THEN CALL SYSTEM$WAIT(60); waited := waited + 60; END IF;
  END WHILE;
  IF (got = 0) THEN RAISE lock_busy; END IF;

  -- steps 2 and 3: copy and verify every table of the group (generated per entity from config; one shown)
  CALL OPS.CONTROL.SP_ARCHIVE_COPY(:run_id, 'SILVER.TRADES.TRADE_EVENT_HOT', 'SILVER.TRADES.TRADE_EVENT_COLD',
                                   'OPS.CONTROL.ARCHIVE_BATCH_TRADE_EVENT', 'TRADE_EVENT_ID', 'TRADE_DATE', :new_wm);
  CALL OPS.CONTROL.SP_ARCHIVE_COPY(:run_id, 'GOLD.TRADES.FCT_TRADE_HOT', 'GOLD.TRADES.FCT_TRADE_COLD',
                                   'OPS.CONTROL.ARCHIVE_BATCH_FCT_TRADE', 'TRADE_EVENT_ID', 'TRADE_DATE', :new_wm);
  SELECT COUNT_IF(batch_rows <> cold_rows_ok) INTO :bad FROM OPS.MONITOR.ARCHIVE_VERIFY WHERE run_id = :run_id;
  IF (bad > 0) THEN RAISE verify_failed; END IF;

  -- step 4: watermark, SILVER hot delete and audit together
  BEGIN TRANSACTION;
  UPDATE OPS.CONTROL.ARCHIVE_WATERMARK SET hot_from_date = :new_wm, updated_at = SYSDATE(), run_id = :run_id
   WHERE wm_group = :P_GROUP;
  DELETE FROM SILVER.TRADES.TRADE_EVENT_HOT t USING OPS.CONTROL.ARCHIVE_BATCH_TRADE_EVENT b
   WHERE t.trade_event_id = b.trade_event_id AND t.commit_ts = b.commit_ts AND t.change_seq = b.change_seq;
  INSERT INTO OPS.CONTROL.ARCHIVE_AUDIT (run_id, wm_group, entity, event_date, rows_moved, old_watermark, new_watermark, archived_at)
    SELECT :run_id, :P_GROUP, entity, event_date, batch_rows, :old_wm, :new_wm, SYSDATE()
      FROM OPS.MONITOR.ARCHIVE_VERIFY WHERE run_id = :run_id;
  -- Gold can lag SILVER by one unpublished run: queue moved keys whose Gold version is older for re-derivation
  INSERT INTO OPS.MONITOR.LATE_CORRECTION_LOG (entity, key_value, old_event_date, new_event_date, old_tier, new_tier,
         change_kind, commit_ts, change_seq, dw_merged_at, run_id)
  SELECT 'TRADE_EVENT', s.trade_event_id, s.trade_date, s.trade_date, 'COLD', 'COLD', 'COLD_CORRECTION',
         s.commit_ts, s.change_seq, SYSDATE(), :run_id
    FROM OPS.CONTROL.ARCHIVE_BATCH_TRADE_EVENT s
    LEFT JOIN OPS.CONTROL.ARCHIVE_BATCH_FCT_TRADE g ON g.trade_event_id = s.trade_event_id
   WHERE g.trade_event_id IS NULL OR s.commit_ts > g.commit_ts OR (s.commit_ts = g.commit_ts AND s.change_seq > g.change_seq);
  COMMIT;

  -- step 5: Gold hot copies (hidden by the view since step 4)
  DELETE FROM GOLD.TRADES.FCT_TRADE_HOT t USING OPS.CONTROL.ARCHIVE_BATCH_FCT_TRADE b
   WHERE t.trade_event_id = b.trade_event_id AND t.commit_ts = b.commit_ts AND t.change_seq = b.change_seq;
  DELETE FROM GOLD_BUILD.TRADES.FCT_TRADE_HOT t WHERE t.trade_date < :new_wm;

  UPDATE OPS.CONTROL.ENTITY_LOCK SET locked_by = NULL, lock_owner = NULL WHERE lock_name = :P_GROUP AND locked_by = :token;
  RETURN 'ARCHIVED TO ' || TO_VARCHAR(new_wm);
EXCEPTION
  WHEN OTHER THEN
    ROLLBACK;
    UPDATE OPS.CONTROL.ENTITY_LOCK SET locked_by = NULL, lock_owner = NULL WHERE lock_name = :P_GROUP AND locked_by = :token;
    RAISE;
END;
$$;

-- one table: persisted batch, guarded merge into cold, per-day verification by key and version
CREATE OR REPLACE PROCEDURE OPS.CONTROL.SP_ARCHIVE_COPY(P_RUN STRING, P_HOT STRING, P_COLD STRING, P_BATCH STRING,
                                                        P_KEY STRING, P_DATE_COL STRING, P_WM DATE)
RETURNS STRING LANGUAGE SQL EXECUTE AS OWNER AS
$$
DECLARE
  dyn_sql STRING; cols STRING; set_list STRING; vals STRING; wm_lit STRING;
BEGIN
  wm_lit := '''' || TO_VARCHAR(P_WM, 'YYYY-MM-DD') || '''::DATE';
  -- hot and cold tables of a pair have the same columns (7.1); read them from the cold table's database
  dyn_sql := 'SELECT LISTAGG(column_name, '', '') WITHIN GROUP (ORDER BY ordinal_position),'
    || ' LISTAGG(column_name || '' = b.'' || column_name, '', '') WITHIN GROUP (ORDER BY ordinal_position),'
    || ' LISTAGG(''b.'' || column_name, '', '') WITHIN GROUP (ORDER BY ordinal_position)'
    || ' FROM ' || SPLIT_PART(P_COLD, '.', 1) || '.INFORMATION_SCHEMA.COLUMNS'
    || ' WHERE table_schema = ''' || SPLIT_PART(P_COLD, '.', 2) || ''' AND table_name = ''' || SPLIT_PART(P_COLD, '.', 3) || '''';
  LET rs RESULTSET := (EXECUTE IMMEDIATE :dyn_sql);
  LET c1 CURSOR FOR rs;
  OPEN c1; FETCH c1 INTO cols, set_list, vals; CLOSE c1;
  dyn_sql := 'DELETE FROM ' || P_BATCH;
  EXECUTE IMMEDIATE :dyn_sql;
  dyn_sql := 'INSERT INTO ' || P_BATCH || ' SELECT * FROM ' || P_HOT || ' WHERE ' || P_DATE_COL || ' < ' || wm_lit;
  EXECUTE IMMEDIATE :dyn_sql;
  dyn_sql := 'MERGE INTO ' || P_COLD || ' t USING ' || P_BATCH || ' b ON t.' || P_KEY || ' = b.' || P_KEY
    || ' WHEN MATCHED AND (b.commit_ts > t.commit_ts OR (b.commit_ts = t.commit_ts AND b.change_seq > t.change_seq))'
    || ' THEN UPDATE SET ' || set_list
    || ' WHEN NOT MATCHED THEN INSERT (' || cols || ') VALUES (' || vals || ')';
  EXECUTE IMMEDIATE :dyn_sql;
  dyn_sql := 'INSERT INTO OPS.MONITOR.ARCHIVE_VERIFY (run_id, entity, event_date, batch_rows, cold_rows_ok)'
    || ' SELECT ''' || P_RUN || ''', ''' || P_HOT || ''', b.' || P_DATE_COL || ', COUNT(*),'
    || ' COUNT_IF(t.commit_ts > b.commit_ts OR (t.commit_ts = b.commit_ts AND t.change_seq >= b.change_seq))'
    || ' FROM ' || P_BATCH || ' b LEFT JOIN ' || P_COLD || ' t ON t.' || P_KEY || ' = b.' || P_KEY
    || ' GROUP BY b.' || P_DATE_COL;
  EXECUTE IMMEDIATE :dyn_sql;
  RETURN 'OK';
END;
$$;
