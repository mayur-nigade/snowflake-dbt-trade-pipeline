# Enterprise governance extension (Horizon Catalog)

Run after dynamic-tables/01–03 (Gold must contain data). Enterprise Edition or higher required for sensitive classification, masking and row access policies. The original dynamic tables remain unchanged. Horizon Catalog is built in, not a separate catalog object to create.

## Execution
1. 11_roles.sql: account role hierarchy, lab-specific grants and ownership boundaries.
2. 12_customer_data.sql: synthetic customer PII joined to the existing Gold customer sales.
3. 13_policies.sql: custom sensitivity tag, tag-based masking, row policy and secure consumption view.
4. 14_classification.sql: optional one-time classification and optional automatic classification profile.
5. 15_role_tests.sql: verify restricted and privileged query results; intentional access denial is commented.
6. 16_audit_and_pause.sql: inspect tags, policies, audit history; disable automatic classification if enabled; suspend original lab.

Roles: DT_LAB_GOV_ADMIN owns the governance schema and policy objects; DT_LAB_EU_ANALYST and DT_LAB_APAC_ANALYST see only their assigned region with PII masked; DT_LAB_COMPLIANCE sees both regions and unmasked synthetic PII. SYSADMIN retains ownership of the existing engineering pipeline. The lab user requires access to ACCOUNTADMIN, SECURITYADMIN, SYSADMIN and the custom test roles. All custom roles roll up to SYSADMIN for the lab; production should separate privileged users and use distinct engineering, security and governance teams. Do not grant ACCOUNTADMIN to service users.

No analyst gets SELECT on Gold, Bronze, Silver or customer base data through these roles. Secure view grants are deliberately limited to one consumption object. Existing unrelated role grants are not changed. Use secondary roles NONE during tests. For genuine separation, validate with a distinct analyst user with no elevated roles.

Classification is discovery; it does not by itself enforce masking. Known synthetic name and email columns are manually tagged for deterministic masking. Optional classification detects categories and can auto-apply system tags plus a separate discovery tag; review results before mapping into production policy tags. Synthetic values may not be recognized; do not assume classification is perfect. Profile scheduling is disabled by default to save credits. No real customer information is used.

In Snowsight inspect the database explorer/catalog, data classification in Trust Center, and Tags & policies. Menu names and permissions can vary. Account Usage audit views can lag. The existing Gold dynamic table is not secured directly; consumer access is only through a secure view over governed customer rows joined to Gold. No PII in Bronze/Silver/Gold in this lab. In a real pipeline protect raw PII from ingestion onwards, enforce the correct refresh-role privileges, and verify that any upstream policies are compatible with incremental refresh.

References: [Classification](https://docs.snowflake.com/en/user-guide/classify-auto), [Tag-based masking](https://docs.snowflake.com/en/user-guide/tag-based-masking-policies), [Row access](https://docs.snowflake.com/en/user-guide/security-row-intro), [Dynamic table privileges](https://docs.snowflake.com/en/user-guide/dynamic-tables/privileges).

SQL not executed in a live Snowflake account. Run statement by statement; review grants and expected results before deploying outside a trial.
