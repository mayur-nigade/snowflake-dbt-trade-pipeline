# Fast metadata-driven Snowflake lab
## Goal
Learn the core enterprise ingestion/CDC patterns without AWS, IAM, Python, dbt installation, or custom RBAC. New isolated TRADE_META_LAB and META_LAB_WH; existing enterprise/ and labs/ remain unchanged. All SQL uses ACCOUNTADMIN for learning only. X-Small warehouse auto-resumes and suspends after 60s; consumes trial credits and internal-stage storage. Do not run on production.

## Run order (choose ONE mode)
- Recommended: execute 00_setup.sql, 01_metadata.sql, 02_fixture_files.sql, 03_ingestion.sql, 04_cdc.sql, 05_serving.sql, 06_acceptance.sql, 06b_onboard.sql, 07_monitoring.sql in order, using Snowsight Run All for each file.
- Fast: use RUN_ALL.sql, which concatenates those nine scripts. Stop on any unexpected error and inspect the first failed statement; do not blindly rerun the entire file.
- Optional: 08_optional_dynamic.sql after tests pass. Creates a comparison dynamic table, then suspends it.
- Always finish with 09_pause.sql. The triggered task is created suspended; do not enable it during manual tests.

## What each stage teaches
00: one warehouse, database, internal stage, CSV-as-text NDJSON format, append-only stream before first load.
01: SOURCE_CONFIG selects enabled sources and keys; COLUMN_RULE configures field validation; FILE_MANIFEST lists expected files and counts; FILE_AUDIT/COPY_RESULTS log COPY attempts; EVENT_WORK and BATCH_AUDIT track each CDC run; WATERMARK is observational, not a filter for late data.
02: exports ten TPC-H orders, matching customers, five parts, and deterministic small control events. Synthetic A/B/C test orders use distinct keys. These are orders, not real trades. Stage filenames are immutable.
03: LOAD_BATCH(batch_id) dynamically loads only READY, enabled manifest rows from one stage using COPY ON_ERROR=CONTINUE; file paths are allowlisted. Count discrepancies, missing or failed files enter FILE_QUARANTINE; COPY_RESULTS stores native output when available. Inspect INFORMATION_SCHEMA.COPY_HISTORY for file errors.
04: APPLY_CDC(FALSE) consumes the raw stream and parses each line with TRY_PARSE_JSON, validates metadata, rejects conflicts, deduplicates, inserts immutable accepted history, MERGEs latest state by source sequence, preserves tombstones, updates watermark and audit in one transaction. Late lower-sequence events enter ledger, not current state. APPLY_CDC(TRUE) is an intentional exception after staging; rollback leaves stream offset unchanged. Other exceptions are rethrown and logged. Single writer only; no concurrent calls.
05: current and historical serving, Gold views, reconciliation, SLA and drift reporting. EVENT_SCD2 derives effective-time intervals from full after-images; late events rebuild the logical timeline. At the same effective time highest sequence wins. Current state uses highest source sequence; if source sequence and effective time disagree they represent different meanings. No physical SCD2 table.
06: tests controlled data, not just row counts. Initial A=100 B=200; update A=150 and delete B; late A=120 at seq2 appears only in history; backfill C=75; identical B replay is ignored, cannot resurrect. Six bad rows rejected, valid row in same file accepted. Missing file and intentional count mismatch quarantined, valid partial-file row allowed. Recovery and repair use retained stream/new immutable file. Expected injected failure audit is intentional.
06b: onboard fourth source NATION using only config, column rules, staged file and manifest. Extra N_COMMENT preserved and reported as additive drift. Unsupported schema version rejected.
07: inspect audit, file and record quarantine, COPY history, freshness, stream/task state, failed tests.
08: optional Dynamic Table uses accepted ledger, never raw rejected records; compare keys and sequences both ways.
09: stop task/dynamic refresh/warehouse without dropping anything.

## Expected checkpoints
T01 control total 300 and four initial files reconciled. T02 active control total 150. T03 active control total 225; A as of Jan 2 =120; one duplicate. T04 six record rejects, one accepted mixed-file row, missing file and partial-file audit, zero invalid ledger rows. T05 one row remains on stream after rollback, A4 accepted on retry. T06 repaired order value 5. T07 no duplicate FIX-PRICE and no failed batch arithmetic. T08 three NATION rows and one additive drift field. All TEST_RESULTS should PASS; these are expected outcomes, not observed. One intentionally failed BATCH_AUDIT and file quarantine rows are correct. File reconciliation for intentionally missing/partial files should CHECK.

## Debug/runbook
SELECT * FROM TRADE_META_LAB.DEMO.TEST_RESULTS WHERE STATUS<>'PASS';
SELECT * FROM TRADE_META_LAB.CONTROL.FILE_AUDIT ORDER BY STARTED_AT DESC;
SELECT * FROM TRADE_META_LAB.CONTROL.COPY_RESULTS;
SELECT * FROM TRADE_META_LAB.CONTROL.RECORD_REJECTS;
SELECT * FROM TRADE_META_LAB.CONTROL.BATCH_AUDIT ORDER BY STARTED_AT DESC;
SELECT * FROM TRADE_META_LAB.CONTROL.EVENT_WORK;
LIST @TRADE_META_LAB.RAW.LANDING/inbox/;
If initial COPY fails, inspect file paths, COPY output/history and raw line counts. If CDC fails, fix the procedure/config and call APPLY_CDC(FALSE) again; do not recreate the stream. For failed files, preserve original files and register corrected content under new unique file ID and path. Never FORCE reload partial files; event dedup is secondary protection, not permission to duplicate Bronze. File retry and repair registration remain operator-driven. If a run is interrupted after COPY but before audit, inspect raw rows and history before changing manifest status. Do not rerun fixture export over existing filenames. Re-running full acceptance on already processed fixtures is not a valid test; use a fresh lab namespace after explicit review or new unique fixtures. 
## Scope and review limitations
This is a compact single-writer lab, not a production-ready platform. Uses NDJSON text so malformed JSON is retained and quarantined in CDC; physical decoder errors can still be skipped by COPY and are captured at file/result level, not guaranteed raw-row recovery. Original staged files remain; no physical quarantine move. Missing file and manifest mismatch are deliberately tested; corrupted compression/encoding is not generated. Standard table PKs are informational, file registration uniqueness and single-writer discipline are required. Key definition supports one field, one NDJSON contract, numeric per-key sequence, full after-images. No CDC patch semantics, composite keys, concurrency lock, automated orchestration/retry, task resume, AWS Snowpipe, actual dbt, native semantic view, Cortex, Iceberg or separate RBAC in this fast lab. Gold is SQL views; product and order data are separate because TPC-H orders do not contain part key. Additional production features should be learned after core acceptance.
Static review used Snowflake documentation for COPY, stage formats, metadata, RESULTSET loops, SQLID, and transaction handling. No live Snowflake connection or actual trial execution. Query IDs and all observed PASS/FAIL must be confirmed by user. Existing old branch and main preserved.
