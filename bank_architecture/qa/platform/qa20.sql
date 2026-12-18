--  /  QA-20  /  FX rate late  /  Trade on a day without a rate; rate arrives 2 days later  /  `notional_usd` restated on the next run; `fx_rate_date = trade_date`  / 
SELECT trade_event_id,trade_date,fx_rate_date,notional_usd FROM GOLD.TRADES.FCT_TRADE_HOT WHERE notional_ccy<>'USD';
