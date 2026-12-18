# OMERA Bank Data Platform — revised implementation lab

This workspace implements the named components of the supplied revised architecture in a separate branch/folder. Existing labs are not modified. The source is a small Snowflake TPC-H sample; the deterministic QA29 fixture is separate for CDC edge-case validation, not a second pipeline.

## Architecture
SQL Server/DMS Parquet + Salesforce/AppFlow Parquet + finance manifest CSV → existing S3 `omera-ib-trade-lake/landingzone/bank_dp/` → `RAW.TRADES.STG_LANDING` (existing `OMERA_S3_INT`) → metadata-generated pipes/manual COPY → append-only RAW + quarantine → streams + locked CDC → SILVER hot/cold → dbt incremental/checkpoint models → GOLD_BUILD/test → SP_PUBLISH → GOLD → SEMANTIC.

## Start here
Read [RUN_ORDER.md](RUN_ORDER.md), [spec coverage](docs/SPEC_TRACEABILITY.md), and [QA instructions](qa/README.md). The entire architecture is a proposed implementation, **not live-tested**. Do not run reference snippets, resume tasks or deploy AWS resources until the preceding validation and approval gate has passed.

## Cost and credentials
ACCOUNTADMIN for this isolated trial only; warehouse XSMALL/suspend after 60s. Existing IAM role `arn:aws:iam::515336914780:role/OMERA_SNOWFLAKE_S3_ROLE`, bucket and external volume role reused. No credentials, secret keys, external ID or live account auth copied to this public repository. Snow CLI uses your existing connection; AWS CLI uses your configured credential provider. No new paid AWS resources or scheduled task activation is performed here.

## Static validation
Run `python tools/static_check.py` from this folder. Then install dbt dependencies and run `dbt deps`, `dbt parse` before execution. Report the first failed SQL statement and query ID. Version pin from the document: dbt Core 1.9.4; do not change adapter/runtime independently.

## Production notes
A real bank deployment needs source contracts, actual DMS/AppFlow credentials and endpoints, least-privilege service users, approval-controlled infrastructure, full integration QA, policy validation, rollback rehearsals and monitoring. Do not reuse the trial's ACCOUNTADMIN model in production.
