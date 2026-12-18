# QA pack
QA01–QA28 SQL files contain document scenarios and verification queries. They require executing the scenario action (some require separate sessions, real Snowpipe errors, Snowflake dbt or an elapsed retention period). A row count displayed by a query is not an automated PASS. Capture query IDs and compare expected outcomes in each header.

## QA29
Execute qa29/00_preflight.sql once. Execute baseline and then bootstrap dbt/publish as described in RUN_ORDER; if already bootstrapped run daily+hourly builds to ensure Vault/source dims populated. For 02_R1, 03_R2, 05_R4, 06_R5 and 07_R6, call hourly dbt and publish after each file. For 04_R3 run daily (including vault, snapshots and conformed models) then hourly, publish both. Capture T2's permanent key before/after R3. Final 08_assert compares exact amounts/date/sequence and no duplicate/T3. Compare 7-step merge audit to the document. QA keys intentionally use T1/T2/T3/T4/T9 and are distinct from TPC-H S-* records. Use separate RAW fixture inserts to exercise stream/transaction logic quickly. Do not rerun the fixture on top of a completed QA29 without fresh isolated data.

## Failure variants
Run QA21 with a duplicate in build only, then dbt test must fail; do not run publish manually until investigating audit. For QA1 cancel a running test transaction in a second session; never cancel a production query. For QA26 use two sessions, do not artificially steal the lock. QA13 needs stale stream or controlled recreate exercise; do not lower retention on existing labs.
