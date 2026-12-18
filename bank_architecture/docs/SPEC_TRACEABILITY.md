# Revised specification coverage
Source: user's 3,662-line revised implementation document. This is an implementation inventory, not proof of runtime acceptance. The source document is not copied to the public repository.
 
| Section | Implementation |
|---|---|
| 1, 6–7 | `dbt/`, `ci/`, `reference/`, `aws/terraform/`; bank GitLab protected-environment approvals remain external |
| 2 | dbt profiles, packages, selectors, source definitions, contracts (complete core trade/client; others require real schema contracts), 10 snapshots, 6 seeds, macros, unit tests, exposures, groups |
| 3 | Staging, intermediate, Vault, all named fact/dim/aggregate models, dynamic tables, secure and semantic views. Spec lists ~150 source tables/~420 models but does not supply all physical schemas; only named and sufficiently described sources are implemented. Additional aggregates use full rebuilds unless explicit incremental SQL exists. |
| 4–5 | Audit, durable checkpoints, locking, publish, task graphs, artifacts; runtime gates not exercised |
| 8 | Nine databases, sample data, optional roles and mapping, isolated Git branch |
| 9 | DMS configuration, AppFlow deployment template, finance validation, metadata-defined COPY/pipes/streams, quarantine, file gate, CDC, replay |
| 10–11 | Suspended graphs, history, recon and evidence, incident views; external notifications require approved integrations |
| 12 | QA-1–28 investigation/verification scripts + QA-29 runnable staged RAW input and assertions. Some scenarios need manual fault/elapsed time or AWS input; not autonomous regression suite. |
| 13–14 | Runbook and QA29; see source document for walkthroughs and interview answers |
| B1 | Source SQL Server CDC script and DMS selection configuration; no source server provisioned |
| B2 | Iceberg role/policy, external volume, native alternative, archive copy/verify, cold corrections, tier union |
| B3 | Tags, masking, RAP, mapping, evidence; optional governance requires entitlement/edition validation |
| B4–B7 | history/query profile, migration reference, live SQL drills and hard delete tests |
| C | QA-29 R0–R6; sequence keys verified relative to captured key, not hardcoded numeric sequence values |
 
## Explicit limitations and decisions
- Existing storage integration is read-only. Sample unload uses a temporary export stage and the existing local AWS CLI credential chain solely to transport Parquet/CSV to the same S3 landing path. No parallel ingest pipeline.
- Exact database names retained; preflight blocks collisions. Warehouse names and role policies must be inspected before use.
- No source SQL Server/Salesforce/account login was available; DMS/AppFlow mapping, SNS, Teams, Cortex Search and Terraform infrastructure deployment require user parameters and approval; no services activated.
- The document's snippets had omissions and proposed code. Local static validation is not dbt parse/compile or Snowflake execution. Additional models use reasonable lab-specific fields and simplified logic; do not claim parity to the unspecified production objects. Code in reference/ is illustrative (not bootstrap executable).
- The Iceberg route is the target architecture. Native cold is an explicitly separate training option when external volume verification fails; do not run both or claim it is Iceberg.
- DBT version retained from document; package installation/vendoring requires network on user's machine. Trial features and adapter compatibility are acceptance gates.
- WAP DDL publishes one table at a time; not a multi-table atomic publish. Manual restart and reconciliation mandatory on partial failure.
- Run locks have no automatic stale timeout in lab; release abandoned locks only after confirming no running query or task.
- External notification setup remains a manual approval gate; the incident view provides safe local evidence.
- Grain/contract and exact enterprise-wide reconciliation must be extended when the real source schemas and business logic are available.
