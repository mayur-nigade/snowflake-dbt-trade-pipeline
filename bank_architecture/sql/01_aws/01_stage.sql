USE ROLE ACCOUNTADMIN;
-- Reuse the existing integration; NEVER replace an integration or its external ID.
DESC INTEGRATION OMERA_S3_INT;
SELECT SYSTEM$VALIDATE_STORAGE_INTEGRATION('OMERA_S3_INT','s3://omera-ib-trade-lake/landingzone/','verification_test.txt','list');
CREATE STAGE IF NOT EXISTS RAW.TRADES.STG_LANDING
 URL='s3://omera-ib-trade-lake/landingzone/bank_dp/' STORAGE_INTEGRATION=OMERA_S3_INT;
DESC STAGE RAW.TRADES.STG_LANDING;
LIST @RAW.TRADES.STG_LANDING;
-- Existing LAB_LANDING points to trade_lab_dev/; do not mix unrelated formats into this prefix.
