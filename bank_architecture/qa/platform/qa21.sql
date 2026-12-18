--  /  QA-21  /  Failing test blocks publish  /  Inject a duplicate into `GOLD_BUILD` fact  /  Run red; `GOLD` and Cognos query results unchanged; checkpoints unchanged  / 
SELECT * FROM OPS.DBT.PUBLISH_LOG WHERE status='NOT_PUBLISHED'; SELECT * FROM OPS.DBT.MODEL_CHECKPOINT ORDER BY committed_at DESC;
