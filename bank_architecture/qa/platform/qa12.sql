--  /  QA-12  /  One entity of a group fails  /  Break the allocation batch table grant  /  Other entities merged; task failed; dbt not run; next run after fix catches up  / 
SELECT * FROM OPS.MONITOR.MERGE_RUN_LOG WHERE schedule_group='TRADES' ORDER BY merged_at DESC LIMIT 10;
