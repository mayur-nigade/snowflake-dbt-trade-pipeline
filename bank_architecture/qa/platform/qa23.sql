--  /  QA-23  /  Run lock  /  Start daily dbt; trigger the hourly graph  /  Hourly decision `SKIP_LOCKED`; next hour runs  / 
SELECT * FROM OPS.CONTROL.ENTITY_LOCK; SELECT * FROM OPS.DBT.RUN_GROUP_STATE WHERE last_decision='SKIP_LOCKED';
