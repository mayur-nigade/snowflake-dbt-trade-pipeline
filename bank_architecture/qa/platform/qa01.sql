--  /  QA-1  /  Merge killed mid-transaction  /  Cancel `SP_CDC_MERGE` after step 9 (hot merge) with `SYSTEM$CANCEL_QUERY`  /  SILVER unchanged; `SYSTEM$STREAM_HAS_DATA` true; rerun produces the expected SILVER  / 
SELECT * FROM OPS.MONITOR.MERGE_RUN_LOG WHERE status='FAILED' AND entity='TRADE_EVENT'; SELECT SYSTEM$STREAM_HAS_DATA('RAW.TRADES.TRADE_EVENT_STREAM');
