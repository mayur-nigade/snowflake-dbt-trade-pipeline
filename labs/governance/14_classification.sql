-- Optional Enterprise+ classification. Run after 12 and 13.
USE ROLE ACCOUNTADMIN;
GRANT DATABASE ROLE SNOWFLAKE.CLASSIFICATION_ADMIN TO ROLE DT_LAB_GOV_ADMIN;
USE ROLE DT_LAB_GOV_ADMIN;
USE WAREHOUSE DT_LAB_WH;
USE SCHEMA DT_PIPELINE_LAB.GOVERNANCE;
-- Discover and tag known categories; classifier may not recognize fictional names.
CALL SYSTEM$CLASSIFY('DT_PIPELINE_LAB.GOVERNANCE.CUSTOMER_PII',
  {'sample_count': 100, 'auto_tag': true});
SELECT SYSTEM$GET_CLASSIFICATION_RESULT('DT_PIPELINE_LAB.GOVERNANCE.CUSTOMER_PII');
-- Optional custom discovery tag, separate from the enforced PII_SENSITIVITY tag.
CREATE TAG IF NOT EXISTS PII_DISCOVERED ALLOWED_VALUES 'CONFIDENTIAL';
-- OPTIONAL profile grants and setup. Global APPLY TAG is powerful: lab only.
-- USE ROLE ACCOUNTADMIN;
-- GRANT CREATE SNOWFLAKE.DATA_PRIVACY.CLASSIFICATION_PROFILE ON SCHEMA DT_PIPELINE_LAB.GOVERNANCE TO ROLE DT_LAB_GOV_ADMIN;
-- GRANT APPLY TAG ON ACCOUNT TO ROLE DT_LAB_GOV_ADMIN;
-- USE ROLE DT_LAB_GOV_ADMIN;
-- CREATE SNOWFLAKE.DATA_PRIVACY.CLASSIFICATION_PROFILE IF NOT EXISTS CUSTOMER_PROFILE(
--   {'minimum_object_age_for_classification_days': 0,
--    'maximum_classification_validity_days': 30,
--    'auto_tag': true,
--    'tag_map': {'column_tag_map': [
--       {'tag_name': 'DT_PIPELINE_LAB.GOVERNANCE.PII_DISCOVERED',
--        'tag_value': 'CONFIDENTIAL', 'semantic_categories': ['NAME', 'EMAIL']}
--    ]}});
-- Test profile manually before enabling scheduling:
-- CALL SYSTEM$CLASSIFY('DT_PIPELINE_LAB.GOVERNANCE.CUSTOMER_PII',
--                     'DT_PIPELINE_LAB.GOVERNANCE.CUSTOMER_PROFILE');
-- To enable recurring classification only for this schema:
-- ALTER SCHEMA DT_PIPELINE_LAB.GOVERNANCE
--   SET CLASSIFICATION_PROFILE = 'DT_PIPELINE_LAB.GOVERNANCE.CUSTOMER_PROFILE';
-- Disable scheduling in script 16. Revoke optional global APPLY TAG afterward
-- as ACCOUNTADMIN if granted solely for this exercise.
-- REVOKE APPLY TAG ON ACCOUNT FROM ROLE DT_LAB_GOV_ADMIN;
