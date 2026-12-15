-- Read-only checkpoint after interruption at NATION SOURCE_CONFIG MERGE.
-- Run each section independently; no data mutation.
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE META_LAB_WH;
USE DATABASE TRADE_META_LAB;
USE SCHEMA CONTROL;
-- 1. Find original session, including client-generated queries and canceled/running statements.
SELECT START_TIME,END_TIME,SESSION_ID,QUERY_ID,EXECUTION_STATUS,ERROR_CODE,ERROR_MESSAGE,QUERY_TEXT
FROM TABLE(SNOWFLAKE.INFORMATION_SCHEMA.QUERY_HISTORY_BY_USER(
 END_TIME_RANGE_START=>DATEADD('hour',-4,CURRENT_TIMESTAMP()),RESULT_LIMIT=>10000,INCLUDE_CLIENT_GENERATED_STATEMENT=>TRUE))
WHERE DATABASE_NAME='TRADE_META_LAB' OR WAREHOUSE_NAME='META_LAB_WH'
ORDER BY START_TIME DESC;
-- 2. Previous acceptance results: expected 16 distinct tests T01-T07, all PASS.
SELECT COUNT(DISTINCT TEST_NAME) TESTS_PRESENT,COUNT_IF(COALESCE(STATUS,'FAIL')<>'PASS') NON_PASS_ROWS
FROM DEMO.TEST_RESULTS WHERE TEST_NAME NOT LIKE 'T08%';
SELECT * FROM DEMO.TEST_RESULTS ORDER BY TESTED_AT,TEST_NAME;
SELECT * FROM CONTROL.BATCH_AUDIT ORDER BY STARTED_AT;
-- 3. Locate NATION onboarding checkpoint.
SELECT * FROM CONTROL.SOURCE_CONFIG WHERE SOURCE_NAME='NATION';
SELECT * FROM CONTROL.COLUMN_RULE WHERE SOURCE_NAME='NATION';
LIST @TRADE_META_LAB.RAW.LANDING/inbox/nation.ndjson;
SELECT * FROM CONTROL.FILE_MANIFEST WHERE FILE_ID='nation';
SELECT * FROM CONTROL.FILE_AUDIT WHERE FILE_ID='nation';
SELECT COUNT(*) NATION_RAW_ROWS FROM RAW.LINES WHERE FILE_ID='nation';
SELECT COUNT(*) NATION_PENDING_ROWS FROM RAW.LINE_STREAM WHERE FILE_ID='nation';
SELECT COUNT(*) NATION_ACTIVE_ROWS FROM SILVER.CURRENT_STATE WHERE SOURCE_NAME='NATION' AND OP<>'D';
SELECT * FROM CONTROL.RECORD_REJECTS WHERE FILE_ID='nation';
-- Resume instructions (no automatic mutations):
-- If previous 16 tests all passed, no active execution remains, only SOURCE_CONFIG exists,
-- and neither NATION file nor manifest/raw rows exist: run 06b_onboard.sql in a new worksheet.
-- Its first MERGE is idempotent. If file already exists, skip its COPY INTO stage statement.
-- If manifest status is FAILED/PARTIAL/COUNT_MISMATCH, inspect FILE_AUDIT before retrying.
-- If manifest LOADED and raw rows pending, run APPLY_CDC(FALSE) only after prior tests verified.
-- If 3 NATION rows already active, skip ingestion and run only missing T08 assertions.
-- Finally run 07_monitoring.sql and 09_pause.sql. Do not rerun RUN_ALL.sql.
