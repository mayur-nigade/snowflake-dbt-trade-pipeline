--  /  QA-2  /  Same file loaded twice  /  `COPY … FORCE = TRUE` of a merged file  /  `rows_stale_ignored` = file rows; SILVER and Gold unchanged  / 
SELECT * FROM OPS.MONITOR.MERGE_RUN_LOG WHERE entity='TRADE_EVENT' ORDER BY merged_at DESC LIMIT 2;
