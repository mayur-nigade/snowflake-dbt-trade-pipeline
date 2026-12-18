--  /  QA-5  /  Correction moves a row across the watermark  /  Update hot row to a date below the watermark  /  Row in cold only; log `TIER_MOVE`; `no_key_in_hot_and_cold` passes  / 
SELECT * FROM OPS.MONITOR.LATE_CORRECTION_LOG WHERE change_kind='TIER_MOVE'; SELECT h.trade_event_id FROM SILVER.TRADES.TRADE_EVENT_HOT h JOIN SILVER.TRADES.TRADE_EVENT_COLD c USING(trade_event_id);
