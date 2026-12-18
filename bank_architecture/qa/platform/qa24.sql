--  /  QA-24  /  Quiet night  /  No trades for 6 hours  /  `dbt source freshness` passes (heartbeat); business freshness alert only in trading hours  / 
SELECT * FROM OPS.MONITOR.V_HB_TRADES; SELECT * FROM OPS.MONITOR.V_FEED_LAST_COMMIT;
