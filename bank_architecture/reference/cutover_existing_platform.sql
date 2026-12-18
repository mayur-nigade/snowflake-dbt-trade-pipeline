-- pre/V4.13.0__wap_checkpoints_cdc_columns.sql   (the cut-over to this revision)
CREATE DATABASE IF NOT EXISTS GOLD_BUILD;
CREATE SCHEMA IF NOT EXISTS GOLD_BUILD.TRADES;   -- likewise CONFORMED, RESEARCH, REVENUE, FINANCE, RECON, AUDIT, TEST_FAILURES

-- merge stamp on every SILVER hot table; existing rows get a pre-history value so they are not reprocessed
ALTER TABLE SILVER.TRADES.TRADE_EVENT_HOT ADD COLUMN IF NOT EXISTS
  dw_merged_at TIMESTAMP_NTZ DEFAULT '2000-01-01 00:00:00'::TIMESTAMP_NTZ, dw_run_id VARCHAR;
ALTER TABLE SILVER.TRADES.TRADE_EVENT_HOT ALTER COLUMN dw_merged_at DROP DEFAULT;
ALTER ICEBERG TABLE SILVER.TRADES.TRADE_EVENT_COLD ADD COLUMN IF NOT EXISTS dw_merged_at TIMESTAMP_NTZ(6), dw_run_id VARCHAR;

-- tombstones: event date of the deleted row and the merge stamp
ALTER TABLE SILVER.TRADES.TRADE_EVENT_DELETED ADD COLUMN IF NOT EXISTS event_date DATE, dw_merged_at TIMESTAMP_NTZ;
UPDATE SILVER.TRADES.TRADE_EVENT_DELETED
   SET event_date = last_row:TRADE_DATE::DATE, dw_merged_at = deleted_at
 WHERE dw_merged_at IS NULL;

-- persisted batch table per entity (DML-only use inside the merge transaction)
CREATE TRANSIENT TABLE IF NOT EXISTS OPS.CONTROL.CDC_BATCH_TRADE_EVENT DATA_RETENTION_TIME_IN_DAYS = 0
  AS SELECT *, NULL::VARCHAR AS row_action, NULL::DATE AS prior_event_date, NULL::VARCHAR AS prior_tier,
            NULL::TIMESTAMP_NTZ AS prior_commit_ts, NULL::NUMBER(38,0) AS prior_change_seq
     FROM RAW.TRADES.TRADE_EVENT WHERE 1 = 0;
UPDATE OPS.CONTROL.CDC_TABLE_CONFIG SET batch_table = 'OPS.CONTROL.CDC_BATCH_TRADE_EVENT', batch_mode = 'STREAM'
 WHERE entity = 'TRADE_EVENT';

-- sequences for dimension keys, started above the largest existing key
CREATE SEQUENCE IF NOT EXISTS OPS.CONTROL.SEQ_CLIENT_KEY START = 1000000 INCREMENT = 1 NOORDER;

-- checkpoints: the cut-over point, so the first run after release reads only rows merged since then
INSERT INTO OPS.DBT.MODEL_CHECKPOINT (model_name, clock, committed_hwm, committed_at)
SELECT m.model_name, m.clock, CURRENT_TIMESTAMP()::TIMESTAMP_NTZ, CURRENT_TIMESTAMP()
FROM (SELECT column1 AS model_name, column2 AS clock FROM VALUES
        ('fct_trade_hot', 'MERGE'), ('fct_commission_revenue', 'MERGE'), ('fct_research_readership', 'MERGE'),
        ('agg_exec_commission_desk_day', 'LOAD'), ('agg_exec_commission_desk_day', 'MERGE'),
        ('int_client__xref', 'MERGE'), ('dim_client', 'MERGE'), ('sat_client_salesforce', 'RAW')) m
WHERE NOT EXISTS (SELECT 1 FROM OPS.DBT.MODEL_CHECKPOINT c WHERE c.model_name = m.model_name AND c.clock = m.clock);
