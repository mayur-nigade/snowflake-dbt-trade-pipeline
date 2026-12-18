CREATE OR REPLACE PROCEDURE OPS.CONTROL.SP_CDC_MERGE(
    P_ENTITY STRING,
    P_LOCK_TOKEN STRING,                              -- caller must hold the group lock
    P_SOURCE STRING DEFAULT 'STREAM',                 -- STREAM | FILE | RAW_REPLAY
    P_FROM_LOAD_TS TIMESTAMP_NTZ DEFAULT NULL)        -- RAW_REPLAY only
RETURNS STRING
LANGUAGE SQL
EXECUTE AS OWNER
AS
$$
DECLARE
  dyn_sql STRING;
  run_id    STRING DEFAULT UUID_STRING();
  merged_at TIMESTAMP_NTZ DEFAULT SYSDATE();          -- UTC; stamps every row this run writes
  strm STRING; raw STRING; batch STRING; hot STRING; cold STRING; del STRING; keys STRING; edc STRING;
  cols STRING; grp STRING; wm DATE; held STRING;
  k_plain STRING; k_b STRING; on_bt STRING; on_bx STRING; on_bd STRING; key_val STRING;
  set_list STRING; ins_vals STRING; raw_cols STRING; src_sql STRING; ts_lit STRING; wm_lit STRING;
  b_newer_t STRING DEFAULT '(b.commit_ts > t.commit_ts OR (b.commit_ts = t.commit_ts AND b.change_seq > t.change_seq))';
  n_cold NUMBER DEFAULT 0; n_cold_lookup NUMBER DEFAULT 0;
  not_locked EXCEPTION (-20020, 'caller does not hold the group lock');
BEGIN
  SELECT stream_name, raw_table, batch_table, hot_table, cold_table, deleted_table, key_cols, event_date_col,
         column_list, schedule_group
    INTO :strm, :raw, :batch, :hot, :cold, :del, :keys, :edc, :cols, :grp
    FROM OPS.CONTROL.CDC_TABLE_CONFIG WHERE entity = :P_ENTITY AND is_active;
  SELECT MAX(locked_by) INTO :held FROM OPS.CONTROL.ENTITY_LOCK WHERE lock_name = :grp;
  IF (P_LOCK_TOKEN IS NULL OR held IS DISTINCT FROM P_LOCK_TOKEN) THEN RAISE not_locked; END IF;

  -- generated fragments; key_cols may hold several columns, e.g. 'ALLOCATION_ID,FEE_TYPE_CODE'
  SELECT LISTAGG(TRIM(value), ', ')                                       WITHIN GROUP (ORDER BY index),
         LISTAGG('b.' || TRIM(value), ', ')                                WITHIN GROUP (ORDER BY index),
         LISTAGG('t.' || TRIM(value) || ' = b.' || TRIM(value), ' AND ')   WITHIN GROUP (ORDER BY index),
         LISTAGG('x.' || TRIM(value) || ' = b.' || TRIM(value), ' AND ')   WITHIN GROUP (ORDER BY index),
         LISTAGG('d.' || TRIM(value) || ' = b.' || TRIM(value), ' AND ')   WITHIN GROUP (ORDER BY index),
         LISTAGG('b.' || TRIM(value) || '::VARCHAR', ' || ''|'' || ')      WITHIN GROUP (ORDER BY index)
    INTO :k_plain, :k_b, :on_bt, :on_bx, :on_bd, :key_val
    FROM TABLE(SPLIT_TO_TABLE(:keys, ','));
  SELECT LISTAGG(TRIM(value) || ' = b.' || TRIM(value), ', ') WITHIN GROUP (ORDER BY index),
         LISTAGG('b.' || TRIM(value), ', ')                    WITHIN GROUP (ORDER BY index)
    INTO :set_list, :ins_vals
    FROM TABLE(SPLIT_TO_TABLE(:cols, ','));
  raw_cols := cols || ', op, src_file, src_row, load_ts';
  ts_lit   := '''' || TO_VARCHAR(merged_at, 'YYYY-MM-DD HH24:MI:SS.FF6') || '''::TIMESTAMP_NTZ';
  SELECT IFF(:P_ENTITY='TRADE_EVENT',hot_from_date,'1900-01-01'::DATE) INTO :wm FROM OPS.CONTROL.ARCHIVE_WATERMARK WHERE wm_group = :grp;   -- stable: we hold the lock
  wm_lit   := '''' || TO_VARCHAR(wm, 'YYYY-MM-DD') || '''::DATE';

  IF (P_SOURCE = 'STREAM') THEN
    src_sql := 'SELECT ' || raw_cols || ' FROM ' || strm;
  ELSEIF (P_SOURCE = 'RAW_REPLAY') THEN
    src_sql := 'SELECT ' || raw_cols || ' FROM ' || raw || ' WHERE load_ts > '''
               || TO_VARCHAR(P_FROM_LOAD_TS, 'YYYY-MM-DD HH24:MI:SS.FF6') || '''::TIMESTAMP_NTZ';
  ELSE   -- FILE: only files whose loaded rows and amounts matched the manifest
    src_sql := 'SELECT r.' || REPLACE(raw_cols, ', ', ', r.') || ' FROM ' || raw || ' r JOIN OPS.CONTROL.FILE_AUDIT f'
               || ' ON (f.stage_path = r.src_file OR ENDSWITH(f.stage_path,''/''||r.src_file)) WHERE f.status = ''LOADED'' AND f.entity = ''' || P_ENTITY || ''''
               || ' AND f.loaded_at <= ' || ts_lit;
  END IF;

  BEGIN TRANSACTION;
  -- 1. empty the persisted batch table: DML keeps the transaction open (DDL here would commit it)
  dyn_sql := 'DELETE FROM ' || batch;
  EXECUTE IMMEDIATE :dyn_sql;
  IF (P_SOURCE = 'FILE') THEN    -- advance the stream without consuming rows; files drive the batch
    dyn_sql := 'INSERT INTO ' || batch || ' (' || raw_cols || ') SELECT ' || raw_cols || ' FROM ' || strm || ' WHERE 0 = 1';
  EXECUTE IMMEDIATE :dyn_sql;
  END IF;

  -- 2. Read the source exactly once, retaining every physical record until validation.
  --    For STREAM this INSERT consumes the stream; its offset moves only when this transaction commits.
  dyn_sql := 'INSERT INTO ' || batch || ' (' || raw_cols || ', BATCH_ROW_ID) SELECT ' || raw_cols || ', UUID_STRING() FROM (' || src_sql || ')';
  EXECUTE IMMEDIATE :dyn_sql;

  -- Reject invalid change envelopes before they can affect current state.
  LET bad_expr STRING := 'op IS NULL OR op NOT IN (''I'',''U'',''D'') OR commit_ts IS NULL OR change_seq IS NULL OR ('||edc||' IS NULL AND op <> ''D'')';
  FOR k IN (SELECT TRIM(value) AS K FROM TABLE(SPLIT_TO_TABLE(:keys,','))) DO
    bad_expr := bad_expr || ' OR ' || k.K || ' IS NULL';
  END FOR;
  dyn_sql := 'INSERT INTO RAW.QUARANTINE.QUARANTINE(quarantine_id,entity,file_name,row_number,raw_record,error_code,error_message,batch_id,quarantined_at) SELECT UUID_STRING(),'''||P_ENTITY||''',src_file,src_row,OBJECT_CONSTRUCT(*),''INVALID_CDC'',''Missing key/version/date or invalid operation'','''||run_id||''',SYSDATE() FROM '||batch||' WHERE '||bad_expr;
  EXECUTE IMMEDIATE :dyn_sql;
  dyn_sql := 'DELETE FROM '||batch||' WHERE '||bad_expr;
  EXECUTE IMMEDIATE :dyn_sql;
  -- Identical versions may replay; contradictory payloads for a single version are quarantined.
  LET conflict_sql STRING := 'SELECT '||k_plain||',commit_ts,change_seq FROM '||batch||' GROUP BY '||k_plain||',commit_ts,change_seq HAVING COUNT(DISTINCT HASH('||cols||',op))>1';
  LET join_conflict STRING := REPLACE(on_bx, 'x.', 'x.') || ' AND b.commit_ts=x.commit_ts AND b.change_seq=x.change_seq';
  dyn_sql := 'INSERT INTO RAW.QUARANTINE.QUARANTINE(quarantine_id,entity,file_name,row_number,raw_record,error_code,error_message,batch_id,quarantined_at) SELECT UUID_STRING(),'''||P_ENTITY||''',b.src_file,b.src_row,OBJECT_CONSTRUCT(b.*),''VERSION_CONFLICT'',''Same business key/version has contradictory payload'','''||run_id||''',SYSDATE() FROM '||batch||' b JOIN ('||conflict_sql||') x ON '||join_conflict;
  EXECUTE IMMEDIATE :dyn_sql;
  dyn_sql := 'DELETE FROM '||batch||' b USING ('||conflict_sql||') x WHERE '||join_conflict;
  EXECUTE IMMEDIATE :dyn_sql;
  -- Pick the latest valid version per key after quarantine; deterministic tie break.
  dyn_sql := 'DELETE FROM '||batch||' WHERE batch_row_id IN (SELECT batch_row_id FROM '||batch||' QUALIFY ROW_NUMBER() OVER(PARTITION BY '||k_plain||' ORDER BY commit_ts DESC,change_seq DESC,src_file DESC,src_row DESC,batch_row_id DESC)>1)';
  EXECUTE IMMEDIATE :dyn_sql;

  -- 3. replay protection: an insert or update not newer than the latest tombstone of its key is blocked
  dyn_sql := 'UPDATE ' || batch || ' b SET row_action = ''BLOCKED'''
    || ' FROM (SELECT ' || k_plain || ', commit_ts, change_seq FROM ' || del
    || '       QUALIFY ROW_NUMBER() OVER (PARTITION BY ' || k_plain || ' ORDER BY commit_ts DESC, change_seq DESC) = 1) d'
    || ' WHERE ' || on_bd
    || '   AND (d.commit_ts > b.commit_ts OR (d.commit_ts = b.commit_ts AND d.change_seq >= b.change_seq))';
  EXECUTE IMMEDIATE :dyn_sql;

  -- 4. where does the key live now, and in which version? (hot always; cold only when it can matter)
  dyn_sql := 'UPDATE ' || batch || ' b SET prior_tier = ''HOT'', prior_event_date = x.' || edc
    || ', prior_commit_ts = x.commit_ts, prior_change_seq = x.change_seq'
    || ' FROM ' || hot || ' x WHERE ' || on_bx || ' AND b.row_action IS NULL';
  EXECUTE IMMEDIATE :dyn_sql;
  LET lookup_sql STRING := 'SELECT COUNT_IF(row_action IS NULL AND prior_tier IS NULL AND TRUE) AS N FROM ' || batch;
  LET rs_n RESULTSET := (EXECUTE IMMEDIATE :lookup_sql);
  LET c_n CURSOR FOR rs_n;
  FOR rec IN c_n DO n_cold_lookup := rec.N; END FOR;
  IF (n_cold_lookup > 0 AND P_ENTITY = 'TRADE_EVENT') THEN
    dyn_sql := 'UPDATE ' || batch || ' b SET prior_tier = ''COLD'', prior_event_date = x.' || edc
      || ', prior_commit_ts = x.commit_ts, prior_change_seq = x.change_seq'
      || ' FROM ' || cold || ' x WHERE ' || on_bx || ' AND b.row_action IS NULL AND b.prior_tier IS NULL'
      || ' ';
  EXECUTE IMMEDIATE :dyn_sql;
  END IF;

  -- 5. classify: stale (an equal or newer version exists), delete, or upsert into the tier of the NEW event date
  dyn_sql := 'UPDATE ' || batch || ' SET row_action = CASE'
    || ' WHEN prior_commit_ts IS NOT NULL AND (prior_commit_ts > commit_ts'
    || '      OR (prior_commit_ts = commit_ts AND prior_change_seq >= change_seq)) THEN ''STALE'''
    || ' WHEN op = ''D'' THEN ''DELETE'''
    || ' WHEN ' || edc || ' < ' || wm_lit || ' THEN ''UPSERT_COLD'''
    || ' ELSE ''UPSERT_HOT'' END WHERE row_action IS NULL';
  EXECUTE IMMEDIATE :dyn_sql;
  SELECT COUNT_IF(row_action = 'UPSERT_COLD' OR prior_tier = 'COLD') INTO :n_cold FROM IDENTIFIER(:batch);

  -- 6. record old dates and tier moves for date-scoped rebuilds downstream (dbt reads this log)
  dyn_sql := 'INSERT INTO OPS.MONITOR.LATE_CORRECTION_LOG (entity, key_value, old_event_date, new_event_date,'
    || ' old_tier, new_tier, change_kind, commit_ts, change_seq, dw_merged_at, run_id)'
    || ' SELECT ''' || P_ENTITY || ''', ' || key_val || ', b.prior_event_date,'
    || ' IFF(b.row_action = ''DELETE'', NULL, b.' || edc || '), b.prior_tier,'
    || ' CASE b.row_action WHEN ''UPSERT_HOT'' THEN ''HOT'' WHEN ''UPSERT_COLD'' THEN ''COLD'' END,'
    || ' CASE WHEN b.row_action = ''DELETE'' THEN ''DELETE'''
    || '      WHEN b.prior_tier IS NOT NULL AND b.prior_tier <> IFF(b.row_action = ''UPSERT_HOT'', ''HOT'', ''COLD'') THEN ''TIER_MOVE'''
    || '      WHEN b.prior_event_date <> b.' || edc || ' THEN ''DATE_MOVE'''
    || '      ELSE ''COLD_CORRECTION'' END,'
    || ' b.commit_ts, b.change_seq, ' || ts_lit || ', ''' || run_id || ''''
    || ' FROM ' || batch || ' b WHERE b.row_action IN (''UPSERT_HOT'', ''UPSERT_COLD'', ''DELETE'')'
    || ' AND (b.row_action = ''DELETE'' OR b.row_action = ''UPSERT_COLD'' OR b.prior_tier = ''COLD'''
    || '      OR (b.row_action <> ''DELETE'' AND b.prior_event_date <> b.' || edc || '))';
  EXECUTE IMMEDIATE :dyn_sql;

  -- 7. tombstones only for current deletes (a stale delete is classified STALE above)
  dyn_sql := 'INSERT INTO ' || del || ' (' || k_plain || ', last_row, event_date, deleted_at, commit_ts, change_seq, dw_merged_at, run_id)'
    || ' SELECT ' || k_b || ', OBJECT_CONSTRUCT(b.*), COALESCE(b.prior_event_date,b.' || edc || '), CURRENT_TIMESTAMP()::TIMESTAMP_NTZ,'
    || ' b.commit_ts, b.change_seq, ' || ts_lit || ', ''' || run_id || ''' FROM ' || batch || ' b WHERE b.row_action = ''DELETE''';
  EXECUTE IMMEDIATE :dyn_sql;

  -- 8. remove the old copy: deletes, and rows that move to the other tier
  dyn_sql := 'DELETE FROM ' || hot || ' t USING ' || batch || ' b WHERE ' || on_bt
    || ' AND b.prior_tier = ''HOT'' AND b.row_action IN (''DELETE'', ''UPSERT_COLD'') AND ' || b_newer_t;
  EXECUTE IMMEDIATE :dyn_sql;
  IF (n_cold > 0) THEN
    dyn_sql := 'DELETE FROM ' || cold || ' t USING ' || batch || ' b WHERE ' || on_bt
      || ' AND b.prior_tier = ''COLD'' AND b.row_action IN (''DELETE'', ''UPSERT_HOT'') AND ' || b_newer_t;
  EXECUTE IMMEDIATE :dyn_sql;
  END IF;

  -- 9. guarded upserts: update only if newer, insert if new; every written row gets the merge stamp
  dyn_sql := 'MERGE INTO ' || hot || ' t USING (SELECT * FROM ' || batch || ' WHERE row_action = ''UPSERT_HOT'') b'
    || ' ON ' || on_bt
    || ' WHEN MATCHED AND ' || b_newer_t || ' THEN UPDATE SET ' || set_list
    || ', dw_merged_at = ' || ts_lit || ', dw_run_id = ''' || run_id || ''''
    || ' WHEN NOT MATCHED THEN INSERT (' || cols || ', dw_merged_at, dw_run_id)'
    || ' VALUES (' || ins_vals || ', ' || ts_lit || ', ''' || run_id || ''')';
  EXECUTE IMMEDIATE :dyn_sql;
  IF (n_cold > 0) THEN
    dyn_sql := 'MERGE INTO ' || cold || ' t USING (SELECT * FROM ' || batch || ' WHERE row_action = ''UPSERT_COLD'') b'
      || ' ON ' || on_bt
      || ' WHEN MATCHED AND ' || b_newer_t || ' THEN UPDATE SET ' || set_list
      || ', dw_merged_at = ' || ts_lit || ', dw_run_id = ''' || run_id || ''''
      || ' WHEN NOT MATCHED THEN INSERT (' || cols || ', dw_merged_at, dw_run_id)'
      || ' VALUES (' || ins_vals || ', ' || ts_lit || ', ''' || run_id || ''')';
  EXECUTE IMMEDIATE :dyn_sql;
  END IF;

  -- 10. run log in the same transaction, then commit: SILVER, tombstones, log and stream offset move together
  INSERT INTO OPS.MONITOR.MERGE_RUN_LOG (run_id, entity, schedule_group, source_mode, merged_at, started_at, ended_at,
         rows_read, rows_upsert_hot, rows_upsert_cold, rows_deleted, rows_stale_ignored, rows_tombstone_blocked,
         max_raw_load_ts, status)
  SELECT :run_id, :P_ENTITY, :grp, :P_SOURCE, :merged_at, :merged_at, SYSDATE(),
         COUNT(*), COALESCE(COUNT_IF(row_action = 'UPSERT_HOT'),0), COALESCE(COUNT_IF(row_action = 'UPSERT_COLD'),0),
         COALESCE(COUNT_IF(row_action = 'DELETE'),0), COALESCE(COUNT_IF(row_action = 'STALE'),0), COALESCE(COUNT_IF(row_action = 'BLOCKED'),0),
         MAX(load_ts), 'SUCCESS'
    FROM IDENTIFIER(:batch);
  IF (P_SOURCE = 'FILE') THEN
    UPDATE OPS.CONTROL.FILE_AUDIT SET status = 'MERGED', batch_id = :run_id
     WHERE entity = :P_ENTITY AND status = 'LOADED' AND loaded_at <= :merged_at;
  END IF;
  COMMIT;
  RETURN run_id;
EXCEPTION
  WHEN OTHER THEN
    ROLLBACK;
    INSERT INTO OPS.MONITOR.MERGE_RUN_LOG (run_id, entity, schedule_group, source_mode, merged_at, status, error_message, ended_at)
      VALUES (:run_id, :P_ENTITY, :grp, :P_SOURCE, :merged_at, 'FAILED', :SQLERRM, SYSDATE());
    RAISE;
END;
$$;
