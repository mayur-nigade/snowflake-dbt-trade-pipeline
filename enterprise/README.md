# Enterprise trade pipeline — isolated development project

**Build checkpoint: 12 Dec 2026.** The original 16 SQL lab scripts remain untouched. New work lives only under `enterprise/`.

```mermaid
flowchart LR
  A[Seeded Python CDC generator] --> B[Private AWS S3]
  B --> C[Snowflake stage + COPY/Snowpipe]
  C --> D[Append-only Bronze]
  D --> E[Stream + Tasks + generic MERGE]
  E --> F[Silver current/history]
  F --> G[dbt Gold]
  G --> H[Secured BI / semantic views]
  D --> I[Separate Dynamic Table comparison]
```

**Architecture above is the target, not a claim of completed implementation.**

| Module | Work package | Status |
|---|---|---|
| 01 | Infrastructure, roles and cost controls | GENERATED, NOT EXECUTED |
| 02 | S3, IAM and integrations | NOT STARTED |
| 03 | Synthetic data generator | NOT STARTED |
| 04 | Metadata driven onboarding | NOT STARTED |
| 05 | COPY and Snowpipe | NOT STARTED |
| 06 | CDC Streams, Tasks, MERGE | NOT STARTED |
| 07 | Dynamic Tables comparison | NOT STARTED |
| 08 | dbt Gold models and tests | NOT STARTED |
| 09 | Horizon governance | NOT STARTED |
| 10 | MV, performance, clone and Time Travel | NOT STARTED |
| 11 | Semantic layer | NOT STARTED |
| 12 | Cortex / CoCo (account-gated) | NOT STARTED |
| 13 | Iceberg and sharing (optional) | NOT STARTED |
| 14 | Monitoring, reconciliation and alerting | NOT STARTED |
| 15 | CI/CD | NOT STARTED |
| 16 | Pause, idle verification and cleanup | NOT STARTED |

## Two-day plan

**Day 1 AM:** 01–05 (preflight, AWS permission checks, generator, metadata, ingestion). **Day 1 PM:** 06–07, CDC and comparison tests. **Day 2 AM:** 08–10, dbt, Horizon, query tuning. **Day 2 PM:** 11–16, governed analytics, optional AI/Iceberg, observability, CI/CD and cleanup. Optional features must not block core acceptance.

## Contracts and cost boundaries

Database `TRADE_LAB_DEV`; schemas RAW_TRADES, RAW_CRM, RAW_REFERENCE, SILVER, GOLD, CONTROL, GOVERNANCE, MONITORING, SEMANTIC, LAB_COMPARE. Initial smoke run uses **1k trades, 100 customers, 50 securities, 20 counterparties**, plus small market/FX. CDC requires EVENT_ID, OP, SOURCE_SEQ, COMMIT_TS UTC, SCHEMA_VERSION, SOURCE_TABLE and BATCH_ID. Bronze retains raw payload, file and row metadata; Silver retains tombstones; dbt Gold excludes deleted trades. No production connection or AWS DMS by default.

Follow [Module 01](01_infrastructure/README.md), scripts 00 through 04. User-specific values are in [config example](config/config.example.env). This branch includes only Module 01 at this stage.
