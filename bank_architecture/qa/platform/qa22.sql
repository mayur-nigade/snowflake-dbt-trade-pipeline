--  /  QA-22  /  Retry then publish  /  Fail one daily model, fix, run the retry command  /  `SP_PUBLISH('daily')` publishes; checkpoints promoted once  / 
SELECT * FROM OPS.DBT.PUBLISH_LOG ORDER BY ended_at DESC; SELECT model_name,clock,COUNT(*) FROM OPS.DBT.MODEL_CHECKPOINT GROUP BY 1,2 HAVING count(*)<>1;
