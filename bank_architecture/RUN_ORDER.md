# Day 1 — from S3 to SILVER

Execute individual files in Snowsight using ACCOUNTADMIN; run selected command-line steps locally. Do not blindly paste all SQL.

| Order | Script/action | Why / validation / troubleshoot |
|---|---|---|
| 0 | sql/00_setup/00_preflight.sql | check name collisions, integrations and roles. STOP if an unrelated RAW/SILVER/GOLD/OPS database exists. Check region/account. |
| 1 | sql/00_setup/01_databases.sql, 02_control.sql | exact schemas and control tables; SHOW DATABASES / WAREHOUSES; XSMALL and 60s. |
| 2 | sql/01_aws/01_stage.sql | reuse OMERA_S3_INT; verify LIST. If role assume fails, DESC integration and compare current IAM trust principal and external ID. Never replace integration. |
| 3 | sql/02_raw/01_entities.sql, 01b_batch_upgrade.sql, 02_config.sql | creates all named source objects and config. SELECT entity,raw_table,pipe_name,key_cols,batch_mode FROM OPS.CONTROL.CDC_TABLE_CONFIG. |
| 4 | choose Iceberg: sql/01_aws/02_iceberg_volume.sql then sql/02_raw/03_cold_iceberg.sql; OR 03b_native_cold_training_only.sql | approval gate; verify actual role and external volume trust. Native fallback intentionally not Iceberg. |
| 5 | sql/02_raw/04_silver_union.sql, 05_ingestion_procedures.sql, 06_create_all_pipes.sql | generates Snowpipe via metadata. SHOW PIPES IN ACCOUNT. Pipes AUTO_INGEST FALSE. |
| 6 | sql/03_cdc/01_merge.sql, 02_group.sql, 03_recover.sql, 04_heartbeat_and_checks.sql | transactional batch, version guard, locks, tombstones. SHOW PROCEDURES IN SCHEMA OPS.CONTROL. |
| 7 | sql/04_sample/01_export.sql | TPC-H sample; exports real workbook rows as typed Parquet and finance CSV. LIST @OPS.CONTROL.SAMPLE_EXPORT. |
| 8 | local download/upload commands below | same S3 landing stage; existing role only reads S3, local AWS CLI writes files. |
| 9 | sql/02_raw/07_load_all.sql, finance validation | RAW includes filename,row,load time. Check FILE_AUDIT gate and COPY history. |
| 10 | calls below | apply CDC groups; confirm Silver rows, tombstones, lock released, heartbeat. |

## Local file transfer from sample exports
At repo root, cd bank_architecture. Install/configure Snowflake CLI and AWS CLI in your own environment; use existing named connection and AWS identity. Verify `aws sts get-caller-identity` has account 515336914780 and bucket write privileges for this prefix. Do not create access keys.

```bash
python tools/download_sample.py ./sample_files
python tools/upload_sample.py ./sample_files --upload > register_finance.sql
```

Run generated register_finance.sql in Snowsight BEFORE validation. The uploader refuses overwriting existing files. If a previous run uploaded a file, inspect S3 instead of overwriting. Verify `LIST @RAW.TRADES.STG_LANDING` then run 07_load_all. If metadata filename is different, match uploaded S3 key to actual RAW SRC_FILE and correct FILE_AUDIT.STAGE_PATH before validating. Do not set LOADED manually.

```sql
CALL OPS.CONTROL.SP_VALIDATE_FINANCE_GROUP();
SELECT * FROM OPS.CONTROL.FILE_AUDIT;
SELECT * FROM RAW.QUARANTINE.QUARANTINE;
CALL OPS.CONTROL.SP_CDC_MERGE_GROUP('TRADES');
CALL OPS.CONTROL.SP_CDC_MERGE_GROUP('READERSHIP');
CALL OPS.CONTROL.SP_CDC_MERGE_GROUP('REVENUE');
CALL OPS.CONTROL.SP_CDC_MERGE_GROUP('SALESFORCE');
CALL OPS.CONTROL.SP_CDC_MERGE_GROUP('FINANCE');
SELECT * FROM OPS.MONITOR.MERGE_RUN_LOG ORDER BY merged_at DESC;
SELECT * FROM SILVER.TRADES.TRADE_EVENT_HOT;
SELECT * FROM OPS.CONTROL.ENTITY_LOCK;
```

## Day 2 — dbt + publication, cold tier, recovery, governance

1. Set up packages locally: `cd dbt && pip install -r requirements.txt && cp profiles.example.yml profiles.yml`. Populate environment variables only. Run dbt deps and dbt parse. Do not commit profiles.yml/private key. Fix parse/compile failures before proceeding.
2. Run sql/05_dbt/02_artifact_export.sql and 03_decision.sql; run sql/06_archive/00_archive_batches.sql and 02_cold_corrections.sql then sql/05_dbt/04_publish.sql. Run optional governance sql/09_governance/01_roles_and_mapping.sql then 02_policies.sql only after checking edition and roles; default dbt governance hooks disabled.
3. Native project deployment from bank_architecture: `python tools/deploy_dbt.py --release r413lab1`. This vendors packages from local dbt deps. Alternatively dbt Core using configured local profile. Do not run both concurrently.
4. Bootstrap all dependencies once (seeds, snapshots, vault, staging, facts and dims). Use local `dbt build --target prod --exclude path:models/semantic path:models/marts/dynamic package:dbt_project_evaluator --vars '{"run_group":"bootstrap"}'` or native SQL below. No automatic task resume.
5. Check node results and tests; publish only when green. Create client current and trade union view via sql/06_archive/03_client_current.sql and 04_trade_union.sql. Run sql/06_archive/01_archive.sql after all fact tables exist. Validate current/cold and published totals.
6. Build semantic views separately via `dbt build --selector release_views --exclude path:models/marts/dynamic --target prod`. Dynamic tables refresh and Cortex features require approval; do not run full release_views automatically. Optional semantic DDL under sql/10_semantic.
7. Execute sql/08_monitor/01_recon.sql, 02_history.sql, 03_evidence.sql; assess logs. Test all QA scenarios using qa/README.md, prioritise QA29.
8. Only after approval, deploy sql/07_orchestration/01_finalizer.sql through 05_graph_config.sql. Tasks are created suspended. Never execute 99_enable_approved.sql without approval. Verify one manual task graph, inspect TASK_HISTORY, then suspend.
9. Run sql/99_pause.sql at end. Stop any AWS test services you explicitly created; nothing here provisions them by default.

```sql
EXECUTE DBT PROJECT OPS.DBT.BANK_DP ARGS='build --target prod --exclude path:models/semantic path:models/marts/dynamic package:dbt_project_evaluator --vars ''{"run_group":"bootstrap"}''' DBT_VERSION='1.9.4';
SELECT * FROM OPS.DBT.DBT_NODE_RESULT ORDER BY logged_at DESC;
CALL OPS.DBT.SP_PUBLISH('bootstrap');
SELECT * FROM OPS.DBT.MODEL_CHECKPOINT;
```

**Manual incremental run:** run relevant merge group and then dbt `build --selector hourly_trades --target prod --vars '{"run_group":"hourly_trades"}'`; publish `CALL OPS.DBT.SP_PUBLISH('hourly_trades');`. Daily selector similarly. In the trial do not execute concurrent manual runs. If a source fails, check MERGE_RUN_LOG and retry from stream. If dbt fails, keep checkpoint unchanged and rerun build; if publish fails partway, inspect PUBLISH_LOG and rerun after fix. Do not use FORCE or full-refresh in the normal pipeline.

## Production-only gates
AWS DMS and AppFlow templates are under aws/; actual SQL Server server/endpoint, Salesforce connector and SNS/Teams credentials must be provisioned separately with approval. Scope policies to documented prefixes. Use existing storage IAM principal and external ID from current DESCRIBE output, never old account values. Finance manifest Lambda validates checksum/count/amount before routing; register manifest using SQL API via a separately approved identity. The trial uses the same validation and file metadata in manual mode. See docs/SPEC_TRACEABILITY.md for incomplete production details and untested assumptions.

### Metadata onboarding
Optional after the initial pipeline works: run sql/02_raw/08_onboard_entity.sql; GET the NATION export to a local folder and upload to `s3://omera-ib-trade-lake/landingzone/bank_dp/dms/trades/nation/` using AWS CLI. Then run `CALL OPS.CONTROL.SP_COPY_ENTITY('NATION',FALSE);` and `CALL OPS.CONTROL.SP_CDC_MERGE_GROUP('TRADES');`. Verify three keys in SILVER.TRADES.NATION_HOT; no core procedure changes.
