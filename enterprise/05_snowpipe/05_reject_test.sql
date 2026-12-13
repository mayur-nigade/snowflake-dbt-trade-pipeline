-- Optional failure drill. Exports two newline-delimited strings to an isolated batch prefix.
USE ROLE DEV_TRADE_INGEST;
USE WAREHOUSE DEV_TRADE_INGEST_WH;
COPY INTO @TRADE_LAB_DEV.RAW_TRADES.LAB_LANDING/batch/reject_test/test_
FROM (SELECT column1 FROM VALUES ('{"SOURCE_TABLE":"ORDERS","OP":"I","SOURCE_SEQ":1,"EVENT_ID":"DQ-NULL-KEY"}'),('{"broken":'))
FILE_FORMAT=(TYPE=CSV FIELD_DELIMITER=NONE FIELD_OPTIONALLY_ENCLOSED_BY=NONE ESCAPE_UNENCLOSED_FIELD=NONE COMPRESSION=GZIP) OVERWRITE=FALSE;
-- Run 01_ingest.sql, 03_capture_errors.sql, 04_recover_raw_rejects.sql, then APPLY_CDC.
-- Expected: malformed line in INGEST_RAW_REJECTS; file error in INGEST_REJECTS;
-- valid JSON missing key in CONTROL.REJECTS after CDC. No new active order.
