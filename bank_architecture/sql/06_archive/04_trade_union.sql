-- post/R__view_fct_trade.sql  (hot/cold union with one watermark per group, explicit columns)
CREATE OR REPLACE SECURE VIEW GOLD.TRADES.FCT_TRADE
  COPY GRANTS
AS
WITH wm AS (SELECT hot_from_date FROM OPS.CONTROL.ARCHIVE_WATERMARK WHERE wm_group = 'TRADES')
SELECT trade_event_id, trade_id, event_type, trade_date, trade_ts_utc, client_key, instrument_key, desk_id,
       legal_entity_key, quantity, price, notional_ccy, notional_local, notional_usd, fees_usd, fx_rate_date,
       commit_ts, change_seq
  FROM GOLD.TRADES.FCT_TRADE_HOT  WHERE trade_date >= (SELECT hot_from_date FROM wm)
UNION ALL
SELECT trade_event_id, trade_id, event_type, trade_date, trade_ts_utc, client_key, instrument_key, desk_id,
       legal_entity_key, quantity, price, notional_ccy, notional_local, notional_usd, fees_usd, fx_rate_date,
       commit_ts, change_seq
  FROM GOLD.TRADES.FCT_TRADE_COLD WHERE trade_date <  (SELECT hot_from_date FROM wm);
