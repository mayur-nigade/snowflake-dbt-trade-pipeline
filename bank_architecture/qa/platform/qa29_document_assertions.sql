-- 1. one row per key, expected values
select trade_event_id, trade_date, client_key, notional_usd, change_seq
from GOLD.TRADES.FCT_TRADE
where trade_event_id in ('T1', 'T2', 'T3', 'T4', 'T9') order by 1;
-- expected: T1 2026-12-17 1001 120.00 130 | T2 2026-12-01 9001 250.00 112 | T4 2026-09-10 1001 550.00 111 | T9 2025-08-20 1001 950.00 140

-- 2. no duplicates in either tier, no key in both tiers
select trade_event_id, count(*) from GOLD.TRADES.FCT_TRADE group by 1 having count(*) > 1;               -- 0 rows

-- 3. the inferred member kept its key and was completed
select client_key, is_inferred, client_legal_name, survivor_durable_key
from GOLD.CONFORMED.DIM_CLIENT where golden_client_id = 'TRD:A200';                                  -- 9001, false, Northwind Capital LLP, 9002

-- 4. merge classification per run
select run_id, rows_read, rows_upsert_hot, rows_upsert_cold, rows_deleted, rows_stale_ignored, rows_tombstone_blocked
from OPS.MONITOR.MERGE_RUN_LOG where entity = 'TRADE_EVENT' and merged_at >= '2026-12-16 10:00' order by merged_at;

-- 5. tombstones: T3 and T1 only; no tombstone for the stale delete of T2
select trade_event_id, change_seq from SILVER.TRADES.TRADE_EVENT_DELETED where trade_event_id in ('T1', 'T2', 'T3');  -- T1 120, T3 107

-- 6. aggregates: no row for the emptied date
select count(*) from GOLD.REVENUE.AGG_EXEC_TRADE_COUNT_DESK_DAY where trade_date = '2026-12-16';        -- 0

-- 7. date move recorded for downstream rebuilds
select key_value, old_event_date, new_event_date, change_kind from OPS.MONITOR.LATE_CORRECTION_LOG
where entity = 'TRADE_EVENT' and key_value in ('T2', 'T9');            -- T2 2026-12-16 → 2026-12-01 DATE_MOVE; T9 COLD_CORRECTION
