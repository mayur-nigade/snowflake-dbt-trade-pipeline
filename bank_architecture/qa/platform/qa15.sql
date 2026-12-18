--  /  QA-15  /  Late `commit_ts`  /  Row whose `commit_ts` is two days older than rows already merged  /  Picked up by the next dbt run (window is on `dw_merged_at`)  / 
SELECT * FROM GOLD.TRADES.FCT_TRADE_HOT WHERE src_merged_at>commit_ts ORDER BY src_merged_at DESC;
