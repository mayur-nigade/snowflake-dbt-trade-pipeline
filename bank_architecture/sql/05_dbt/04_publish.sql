CREATE OR REPLACE PROCEDURE OPS.DBT.SP_PUBLISH(P_RUN_GROUP STRING)
RETURNS STRING LANGUAGE SQL EXECUTE AS OWNER AS
$$
DECLARE
  dyn_sql STRING;
  pub_id STRING DEFAULT UUID_STRING();
  started TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP();
  last_pub TIMESTAMP_LTZ; latest_status STRING; latest_id STRING; latest_count NUMBER; n_nodes NUMBER; n_bad NUMBER; n_tab NUMBER DEFAULT 0; hwm TIMESTAMP_NTZ;
  not_green EXCEPTION (-20010, 'run group has red nodes; nothing published');
BEGIN
  SELECT COALESCE(MAX(last_published_at), '1900-01-01'::TIMESTAMP_LTZ) INTO :last_pub
    FROM OPS.DBT.RUN_GROUP_STATE WHERE run_group = :P_RUN_GROUP;

  SELECT MAX_BY(status,started_at),MAX_BY(invocation_id,started_at) INTO :latest_status,:latest_id
    FROM OPS.DBT.DBT_INVOCATION WHERE run_group=:P_RUN_GROUP AND started_at>:last_pub;
  SELECT COUNT(*) INTO :latest_count FROM OPS.DBT.DBT_NODE_RESULT WHERE invocation_id=:latest_id;
  IF (latest_status='RUNNING' OR (latest_status='FAILED' AND latest_count=0)) THEN RAISE not_green; END IF;
  -- latest result per node over every invocation of this group since the last publish (retries count)
  CREATE OR REPLACE TEMPORARY TABLE OPS.DBT.TMP_PUB_NODES AS
    SELECT r.*
      FROM OPS.DBT.DBT_NODE_RESULT r
      JOIN OPS.DBT.DBT_INVOCATION i ON i.invocation_id = r.invocation_id
     WHERE i.run_group = :P_RUN_GROUP AND i.started_at > :last_pub AND i.status <> 'RUNNING'
    QUALIFY ROW_NUMBER() OVER (PARTITION BY r.unique_id ORDER BY r.logged_at DESC) = 1;

  SELECT COUNT(*), COALESCE(COUNT_IF(status IN ('error', 'fail', 'skipped')),0) INTO :n_nodes, :n_bad FROM OPS.DBT.TMP_PUB_NODES;
  IF (n_nodes = 0) THEN
    INSERT INTO OPS.DBT.PUBLISH_LOG (publish_id, run_group, status, started_at, ended_at)
      VALUES (:pub_id, :P_RUN_GROUP, 'NOTHING_TO_PUBLISH', :started, CURRENT_TIMESTAMP());
    RETURN 'NOTHING_TO_PUBLISH';
  END IF;
  SELECT COALESCE(:n_bad,0) + COUNT(*) INTO :n_bad FROM OPS.CONTROL.PUBLISH_EXPECTED e WHERE e.run_group=:P_RUN_GROUP
    AND NOT EXISTS(SELECT 1 FROM OPS.DBT.TMP_PUB_NODES n WHERE n.unique_id=e.unique_id AND n.status IN ('success','pass','warn'));
  IF (n_bad > 0) THEN
    INSERT INTO OPS.DBT.PUBLISH_LOG (publish_id, run_group, status, reason, started_at, ended_at)
      VALUES (:pub_id, :P_RUN_GROUP, 'NOT_PUBLISHED', :n_bad || ' red nodes', :started, CURRENT_TIMESTAMP());
    RAISE not_green;
  END IF;

  -- 1. clone every validated Gold table of the group into GOLD, then grant to the domain database role
  LET rs RESULTSET := (SELECT DISTINCT schema_name, alias, read_role FROM OPS.DBT.TMP_PUB_NODES
                        WHERE resource_type = 'model' AND status = 'success' AND publish_flag
                          AND UPPER(database_name) = 'GOLD_BUILD' AND materialized IN ('table', 'incremental'));
  LET c1 CURSOR FOR rs;
  FOR t IN c1 DO
    LET obj STRING := t.schema_name || '.' || t.alias;
    LET role STRING := t.read_role;
    dyn_sql := 'CREATE OR REPLACE TABLE GOLD.' || obj || ' CLONE GOLD_BUILD.' || obj || ' COPY GRANTS';
  EXECUTE IMMEDIATE :dyn_sql;
    IF (role IS NOT NULL AND role <> '') THEN
      dyn_sql := 'GRANT SELECT ON TABLE GOLD.' || obj || ' TO DATABASE ROLE GOLD.' || role;
  EXECUTE IMMEDIATE :dyn_sql;
    END IF;
    n_tab := n_tab + 1;
  END FOR;

  -- 2. group-specific steps
  IF (P_RUN_GROUP IN ('hourly_trades','bootstrap','release')) THEN
    CALL OPS.DBT.SP_APPLY_COLD_CORRECTIONS();          -- Iceberg cold fact, under the TRADES lock (B2)
  -- Dynamic tables refreshed separately after release; may be disabled in trial.
  END IF;

  -- 3. promote checkpoints of every model that succeeded in this group since the last publish
  BEGIN TRANSACTION;
  MERGE INTO OPS.DBT.MODEL_CHECKPOINT c
  USING (
    SELECT p.model_name, p.clock, MAX(p.pending_hwm) AS hwm, MAX_BY(p.invocation_id, p.pending_hwm) AS inv
      FROM OPS.DBT.MODEL_CHECKPOINT_PENDING p
      JOIN OPS.DBT.DBT_INVOCATION i ON i.invocation_id = p.invocation_id
      JOIN OPS.DBT.DBT_NODE_RESULT r ON r.invocation_id = p.invocation_id AND r.node_name = p.model_name
                                    AND r.resource_type = 'model' AND r.status = 'success'
     WHERE i.run_group = :P_RUN_GROUP AND i.started_at > :last_pub AND p.pending_hwm IS NOT NULL
     GROUP BY p.model_name, p.clock) s
  ON c.model_name = s.model_name AND c.clock = s.clock
  WHEN MATCHED AND s.hwm > c.committed_hwm THEN UPDATE SET
       committed_hwm = s.hwm, committed_at = CURRENT_TIMESTAMP(), invocation_id = s.inv, publish_id = :pub_id
  WHEN NOT MATCHED THEN INSERT (model_name, clock, committed_hwm, committed_at, invocation_id, publish_id)
       VALUES (s.model_name, s.clock, s.hwm, CURRENT_TIMESTAMP(), s.inv, :pub_id);

  SELECT MAX(merge_hwm_at_start) INTO :hwm FROM OPS.DBT.DBT_INVOCATION
   WHERE run_group = :P_RUN_GROUP AND started_at > :last_pub AND status = 'SUCCESS';
  MERGE INTO OPS.DBT.RUN_GROUP_STATE s USING (SELECT :P_RUN_GROUP AS rg) x ON s.run_group = x.rg
    WHEN MATCHED THEN UPDATE SET last_published_at = :started, last_publish_id = :pub_id,
                                 merge_hwm_published = GREATEST(COALESCE(s.merge_hwm_published, :hwm), :hwm)
    WHEN NOT MATCHED THEN INSERT (run_group, last_published_at, last_publish_id, merge_hwm_published)
                          VALUES (x.rg, :started, :pub_id, :hwm);
  INSERT INTO OPS.DBT.PUBLISH_LOG (publish_id, run_group, tables_published, status, merge_hwm_published, started_at, ended_at)
    VALUES (:pub_id, :P_RUN_GROUP, :n_tab, 'PUBLISHED', :hwm, :started, CURRENT_TIMESTAMP());
  COMMIT;
  RETURN 'PUBLISHED ' || n_tab;
EXCEPTION
  WHEN OTHER THEN
    ROLLBACK;
    INSERT INTO OPS.DBT.PUBLISH_LOG (publish_id, run_group, status, reason, started_at, ended_at)
      VALUES (:pub_id, :P_RUN_GROUP, 'FAILED', :SQLERRM, :started, CURRENT_TIMESTAMP());
    RAISE;
END;
$$;
