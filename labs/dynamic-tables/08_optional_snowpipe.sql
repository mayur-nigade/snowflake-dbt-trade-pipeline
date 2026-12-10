USE ROLE SYSADMIN;
USE WAREHOUSE DT_LAB_WH;
USE DATABASE DT_PIPELINE_LAB;
-- OPTIONAL, AWS-hosted accounts only for internal-stage auto-ingestion preview.
-- Run only if your trial supports it. Use a separate path/table; never mix COPY and pipe
-- on the same files/target. For other clouds, use AUTO_INGEST = FALSE and REST insertFiles.
SELECT CURRENT_REGION();
CREATE TABLE IF NOT EXISTS BRONZE.PIPE_ORDERS LIKE BRONZE.RAW_ORDERS;
-- Uncomment the CREATE PIPE only on supported AWS accounts.
-- CREATE PIPE BRONZE.ORDERS_PIPE AUTO_INGEST = TRUE AS
-- COPY INTO BRONZE.PIPE_ORDERS
-- FROM (
-- SELECT $1::NUMBER, $2::NUMBER, $3::DATE, $4::NUMBER(18,2), $5::VARCHAR,
-- $6::NUMBER, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER, METADATA$START_SCAN_TIME
-- FROM @BRONZE.ORDERS_STAGE/pipe/
-- )
-- FILE_FORMAT = (FORMAT_NAME = 'BRONZE.ORDERS_CSV')
-- ON_ERROR = SKIP_FILE;
-- After creating the pipe, upload a NEW file (e.g., initial.csv downloaded from batch/)
-- using Snowsight named-stage upload into pipe/ or Snowflake CLI PUT.
-- Do not assume COPY INTO @stage unload emits a supported notification.
-- Observe:
-- SELECT SYSTEM$PIPE_STATUS('DT_PIPELINE_LAB.BRONZE.ORDERS_PIPE');
-- SELECT * FROM TABLE(INFORMATION_SCHEMA.COPY_HISTORY(
-- TABLE_NAME => 'DT_PIPELINE_LAB.BRONZE.PIPE_ORDERS',
-- START_TIME => DATEADD('hour', -24, CURRENT_TIMESTAMP())));
-- SELECT * FROM TABLE(INFORMATION_SCHEMA.VALIDATE_PIPE_LOAD(
-- PIPE_NAME => 'DT_PIPELINE_LAB.BRONZE.ORDERS_PIPE',
-- START_TIME => DATEADD('hour', -24, CURRENT_TIMESTAMP())));
-- Stop serverless ingestion after practice:
-- ALTER PIPE BRONZE.ORDERS_PIPE SET PIPE_EXECUTION_PAUSED = TRUE;
