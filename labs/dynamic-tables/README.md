# Snowflake end-to-end Dynamic Tables lab

A standalone, low-volume learning project inspired by the [Snowpipe + Dynamic Tables + Alerts video](https://youtu.be/kZW-uoOxX4E). This is an adaptation, not the original author's code.

## Architecture
```mermaid
flowchart LR
 A[TPCH_SF1.ORDERS] --> B[Internal stage CSV]
 B --> C[COPY INTO / optional Snowpipe]
 C --> D[Bronze raw events]
 D --> E[Silver latest order dynamic table]
 E --> F[Gold customer sales dynamic table]
 D --> G[Monitoring]
 E --> G
 F --> G
```

## Run in Snowsight
Use a new worksheet, run one numbered script at a time and inspect results. SYSADMIN must have access to SNOWFLAKE_SAMPLE_DATA; if missing, ask ACCOUNTADMIN to grant imported privileges on the shared database to SYSADMIN. No AWS account needed for the core lab. All objects are isolated under DT_PIPELINE_LAB and DT_LAB_WH. Use a fresh lab; don't rerun the file-generation steps on an existing dataset. Existing objects are not replaced.

| Script | Exercise |
|---|---|
| 01_setup.sql | Warehouse, schemas, internal stage, formats, raw table |
| 02_initial_load.sql | Unload 1,000 sample orders into CSV and load file with metadata |
| 03_dynamic_tables.sql | Incremental Silver and Gold with target lag |
| 04_incremental_test.sql | Update, stale event, duplicate and reconciliation |
| 05_monitoring.sql | COPY history, refresh history, query history |
| 06_failure_and_recovery.sql | Deliberate invalid numeric value in isolated dynamic table |
| 07_query_profile.sql | Compare pruning and inspect profile |
| 08_optional_snowpipe.sql | AWS internal-stage auto-ingest preview or REST API option |
| 09_optional_alert.sql | Manual alert execution and audit log |
| 10_pause.sql | Suspend tables and warehouse; optional pipe/alert controls |

Scripts 08–09 are optional. Script 06 has an intentional error: execute individual statements, not Run All. After 10, resume Silver then Gold when needed; long suspension can exceed retention and require reinitialization.

## Expected results
Initial Bronze and Silver each contain 1,000 rows. Gold sums the Silver revenue. Incremental batch has three events for the first order: newer version (+500), old replay, and duplicate newer version. Bronze becomes 1,003; Silver stays 1,000; Gold revenue increases by exactly 500 after successful refresh. The test outputs PASS/FAIL. A repeated COPY of the same file should skip it while load metadata is retained. This is not a substitute for business-key idempotency.

## Observe in Snowsight
Find the dynamic tables in the database explorer; inspect their refresh history and dependency graph. In query history, open the query profile, compare partitions scanned, bytes scanned, spill and execution time. Query Insights may not appear for tiny queries. The core lab uses SQL-generated CSV files; real cloud-event Snowpipe requires additional setup. No email notification integration is created; optional alert writes to an audit table.

## Cost controls
X-Small warehouse, 60-second auto-suspend, five-minute Gold target lag. Suspend all scheduling after the lab; Snowpipe is separately billed serverless compute. Auto-suspend alone does not prevent refreshes from resuming a warehouse. No paid upgrade is needed for the core exercise if trial credits and feature access remain. Verify account balance before larger exercises.

## References
- [Dynamic Tables](https://docs.snowflake.com/en/user-guide/dynamic-tables/overview)
- [Refresh monitoring](https://docs.snowflake.com/en/user-guide/dynamic-tables/monitoring)
- [Snowpipe](https://docs.snowflake.com/en/user-guide/data-load-snowpipe-intro)
- [Alerts](https://docs.snowflake.com/en/user-guide/alerts)

SQL reviewed against documentation, but not executed against a live Snowflake account. This lab covers Dynamic Tables rather than dbt or Streams/Tasks; those are separate implementation patterns.
