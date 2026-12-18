CREATE OR REPLACE PROCEDURE OPS.DBT.SP_EXPORT_DBT_ARTIFACTS(P_DBT_TASK STRING, P_GRAPH_RUN STRING)
RETURNS STRING LANGUAGE SQL EXECUTE AS OWNER AS
$$
DECLARE qid STRING; st STRING; src STRING;
BEGIN
  -- the dbt task's query in this graph run
  SELECT query_id, state INTO :qid, :st
    FROM TABLE(OPS.INFORMATION_SCHEMA.TASK_HISTORY(TASK_NAME => :P_DBT_TASK,
               SCHEDULED_TIME_RANGE_START => DATEADD(hour, -12, CURRENT_TIMESTAMP())))
   WHERE graph_run_group_id = :P_GRAPH_RUN
   ORDER BY completed_time DESC NULLS LAST LIMIT 1;
  IF (qid IS NULL) THEN RETURN 'NO_DBT_RUN'; END IF;
  src := (SELECT SYSTEM$LOCATE_DBT_ARTIFACTS(:qid));
  EXECUTE IMMEDIATE 'COPY FILES INTO @OPS.DBT.ARTIFACTS/prod/' || TO_CHAR(CURRENT_DATE, 'YYYY/MM/DD') || '/' || qid
                    || '/ FROM ''' || src || '''';                                                   -- UA-6
  IF (st = 'SUCCEEDED') THEN
    EXECUTE IMMEDIATE 'REMOVE @OPS.DBT.ARTIFACTS/prod/latest/';
    EXECUTE IMMEDIATE 'COPY FILES INTO @OPS.DBT.ARTIFACTS/prod/latest/ FROM ''' || src || '''';
  END IF;
  UPDATE OPS.DBT.DBT_INVOCATION SET query_id = :qid
   WHERE query_id IS NULL AND env = 'prod' AND started_at >= DATEADD(hour, -12, CURRENT_TIMESTAMP())
     AND run_group = (SELECT run_group FROM OPS.ORCH.GRAPH_CONFIG WHERE dbt_task = :P_DBT_TASK);
  RETURN qid;
END;
$$;
