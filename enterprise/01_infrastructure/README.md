# Module 01 — Enterprise infrastructure and security

**Status: GENERATED, reviewed against Snowflake documentation, NOT executed.**

## Why and architecture

Create a dedicated environment separate from `DT_PIPELINE_LAB` and `DT_LAB_WH`. Ten dev roles isolate build and consumption responsibilities. Ten schemas divide Bronze, Silver, Gold, configuration, audit, governance, semantic and comparison workloads. Five warehouses are initially suspended and explicitly **auto-resume OFF**. The monitor is a learning guardrail, not a total billing cap.

## Run order and expected output

| Step | Repo path | Role | Expected result |
|---|---|---|---|
| 00 | `01_infrastructure/00_preflight.sql` | ACCOUNTADMIN | Region, account, edition; inspect any colliding objects |
| 01 | `01_infrastructure/01_roles.sql` | SECURITYADMIN | 10 dedicated roles |
| 02 | `01_infrastructure/02_warehouses.sql` | ACCOUNTADMIN → SYSADMIN | 5 XS suspended warehouses and a quota-5 resource monitor |
| 03 | `01_infrastructure/03_schemas.sql` | SYSADMIN | `TRADE_LAB_DEV` and 10 custom schemas |
| 04 | `01_infrastructure/04_cost_controls.sql` | SYSADMIN → ACCOUNTADMIN | Restricted grants and SHOW validation |

Execute **one file at a time** in Snowsight Worksheets. Step 00 is read-only (apart from changing your active role); verify your trial credit and expiry **in Snowsight trial tile**. Check AWS billing and Free Tier eligibility separately. Do not execute Steps 01–04 before approving Snowflake resource creation. If a name collision is found, stop; `IF NOT EXISTS` does not verify ownership or configuration.

## Validate: PASS/FAIL

- `SHOW ROLES LIKE 'DEV_TRADE_%';` → exactly **10** roles.
- `SHOW DATABASES LIKE 'TRADE_LAB_DEV';` → **1** matching database.
- `SHOW SCHEMAS IN DATABASE TRADE_LAB_DEV;` → 10 custom schemas plus `INFORMATION_SCHEMA`.
- `SHOW WAREHOUSES LIKE 'DEV_TRADE_%';` → exactly **5**, all XSMALL / SUSPENDED / AUTO_RESUME false / monitor DEV_TRADE_RM.
- `SHOW RESOURCE MONITORS LIKE 'DEV_TRADE_RM';` → quota **5**, thresholds 50/80/100.
- `SHOW GRANTS TO ROLE DEV_TRADE_EU_ANALYST;` → no raw/silver/gold base-table SELECT.
- `SELECT CURRENT_ROLE(), CURRENT_REGION();` → verify expected account and active admin role.

Save screenshots and query IDs in a *private* evidence log, not the public repo if they include account identifiers.

## Failure drill and fix

After grants, select a dedicated least-privilege test role **only if it has been explicitly assigned to a separate test user**. `SELECT` from `TRADE_LAB_DEV.RAW_TRADES` without a table grant should fail with insufficient privilege. Do not respond by granting base access to analysts; later modules create governed, secure consumption views. If `CREATE RESOURCE MONITOR` fails, confirm ACCOUNTADMIN. If a warehouse fails, first confirm the monitor exists and has a unique name. If governance privileges fail, check account edition and privileges; mark BLOCKED, do not upgrade.

## Cost and shutdown

Creating initially suspended warehouses avoids running them immediately. No warehouse is resumed by these scripts. **Compute is not free just because it is XS.** The monitor applies to attached warehouses, not all Snowpipe/serverless, storage, Cortex or AWS costs. After subsequent exercises, suspend warehouses and any scheduled task/pipe/dynamic table/alert separately. Do not touch the previous labs.

## Interview question

**Why use isolated XS warehouses?** To separate ingestion, transformation, dbt and BI workloads; XS keeps trials small. The trade-off is that each resumed warehouse is billed independently, so run one at a time for the lab.

## References

[Trial accounts](https://docs.snowflake.com/en/user-guide/admin-trial-account) · [Warehouses](https://docs.snowflake.com/en/sql-reference/sql/create-warehouse) · [Resource monitors](https://docs.snowflake.com/en/sql-reference/sql/create-resource-monitor) · [Access control](https://docs.snowflake.com/en/user-guide/security-access-control-configure)
