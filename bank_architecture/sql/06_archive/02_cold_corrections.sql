-- Gold cold corrections, called by SP_PUBLISH('hourly_trades') under the TRADES lock
CREATE OR REPLACE PROCEDURE OPS.DBT.SP_APPLY_COLD_CORRECTIONS()
RETURNS STRING LANGUAGE SQL EXECUTE AS OWNER AS
$$
DECLARE token STRING DEFAULT UUID_STRING(); got NUMBER DEFAULT 0; waited NUMBER DEFAULT 0; n NUMBER;
  lock_busy EXCEPTION (-20032, 'TRADES lock busy; corrections stay queued for the next publish');
BEGIN
  SELECT COUNT(*) INTO :n FROM GOLD_BUILD.TRADES.FCT_TRADE_COLD_CORRECTIONS;
  IF (n = 0) THEN RETURN 'NONE'; END IF;
  WHILE (got = 0 AND waited <= 600) DO
    UPDATE OPS.CONTROL.ENTITY_LOCK SET locked_by = :token, lock_owner = 'COLD_CORRECTIONS', locked_at = SYSDATE()
     WHERE lock_name = 'TRADES' AND locked_by IS NULL;
    got := SQLROWCOUNT;
    IF (got = 0) THEN CALL SYSTEM$WAIT(60); waited := waited + 60; END IF;
  END WHILE;
  IF (got = 0) THEN RAISE lock_busy; END IF;
  MERGE INTO GOLD.TRADES.FCT_TRADE_COLD t
  USING (SELECT * FROM GOLD_BUILD.TRADES.FCT_TRADE_COLD_CORRECTIONS WHERE action = 'UPSERT') b
     ON t.trade_event_id = b.trade_event_id
    AND t.trade_date >= (SELECT MIN(window_from) FROM GOLD_BUILD.TRADES.FCT_TRADE_COLD_CORRECTIONS)
  WHEN MATCHED AND (b.commit_ts > t.commit_ts OR (b.commit_ts = t.commit_ts AND b.change_seq > t.change_seq)) THEN UPDATE SET
       trade_id = b.trade_id, event_type = b.event_type, trade_date = b.trade_date, trade_ts_utc = b.trade_ts_utc,
       client_key = b.client_key, instrument_key = b.instrument_key, desk_id = b.desk_id,
       legal_entity_key = b.legal_entity_key, quantity = b.quantity, price = b.price, notional_ccy = b.notional_ccy,
       notional_local = b.notional_local, notional_usd = b.notional_usd, fees_usd = b.fees_usd,
       fx_rate_date = b.fx_rate_date, commit_ts = b.commit_ts, change_seq = b.change_seq,
       src_merged_at = b.src_merged_at, dw_load_ts = b.dw_load_ts, dw_invocation_id = b.dw_invocation_id, dw_model = b.dw_model
  WHEN NOT MATCHED THEN INSERT (trade_event_id, trade_id, event_type, trade_date, trade_ts_utc, client_key, instrument_key,
       desk_id, legal_entity_key, quantity, price, notional_ccy, notional_local, notional_usd, fees_usd, fx_rate_date,
       commit_ts, change_seq, src_merged_at, dw_load_ts, dw_invocation_id, dw_model)
  VALUES (b.trade_event_id, b.trade_id, b.event_type, b.trade_date, b.trade_ts_utc, b.client_key, b.instrument_key,
       b.desk_id, b.legal_entity_key, b.quantity, b.price, b.notional_ccy, b.notional_local, b.notional_usd, b.fees_usd,
       b.fx_rate_date, b.commit_ts, b.change_seq, b.src_merged_at, b.dw_load_ts, b.dw_invocation_id, b.dw_model);
  DELETE FROM GOLD.TRADES.FCT_TRADE_COLD t
   USING (SELECT * FROM GOLD_BUILD.TRADES.FCT_TRADE_COLD_CORRECTIONS WHERE action = 'REMOVE') b
   WHERE t.trade_event_id = b.trade_event_id
     AND (b.commit_ts > t.commit_ts OR (b.commit_ts = t.commit_ts AND b.change_seq >= t.change_seq));
  UPDATE OPS.CONTROL.ENTITY_LOCK SET locked_by = NULL, lock_owner = NULL WHERE lock_name = 'TRADES' AND locked_by = :token;
  RETURN 'APPLIED ' || n;
EXCEPTION
  WHEN OTHER THEN
    UPDATE OPS.CONTROL.ENTITY_LOCK SET locked_by = NULL, lock_owner = NULL WHERE lock_name = 'TRADES' AND locked_by = :token;
    RAISE;
END;
$$;
