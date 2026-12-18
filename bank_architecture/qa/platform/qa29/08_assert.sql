-- Returns zero rows on pass. Sequences are intentionally not hardcoded (the lab may already have generated keys).
WITH expected AS (SELECT column1 id,column2::date dt,column3::number(38,2) amount,column4 seq FROM VALUES
 ('T1','2026-12-17',120,130),('T2','2026-12-01',250,112),('T4','2026-09-10',550,111),('T9','2025-08-20',950,140)),
 actual AS (SELECT trade_event_id id,trade_date dt,notional_usd amount,change_seq seq FROM GOLD.TRADES.FCT_TRADE WHERE trade_event_id IN ('T1','T2','T3','T4','T9'))
SELECT 'MISMATCH' issue,coalesce(e.id,a.id) id FROM expected e FULL JOIN actual a USING(id) WHERE e.id IS NULL OR a.id IS NULL OR e.dt IS DISTINCT FROM a.dt OR e.amount IS DISTINCT FROM a.amount OR e.seq IS DISTINCT FROM a.seq
UNION ALL SELECT 'DUPLICATE',id FROM actual GROUP BY id HAVING COUNT(*)<>1;
SELECT 'KEY_CHANGED' issue FROM OPS.CONTROL.QA29_KEYS b JOIN GOLD.TRADES.FCT_TRADE_HOT f USING(trade_event_id) WHERE f.client_key<>b.client_key;
SELECT 'INFERRED_NOT_COMPLETED' issue FROM GOLD.CONFORMED.DIM_CLIENT WHERE golden_client_id='TRD:A200' AND (is_inferred OR client_legal_name<>'Northwind Capital LLP');
SELECT 'STALE_DELETE_TOMBSTONE' issue FROM SILVER.TRADES.TRADE_EVENT_DELETED WHERE trade_event_id='T2';
SELECT * FROM OPS.MONITOR.MERGE_RUN_LOG WHERE entity='TRADE_EVENT' ORDER BY merged_at;
