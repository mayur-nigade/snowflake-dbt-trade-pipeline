--  /  QA-6  /  Cold correction reaches Gold  /  Update a 15-month-old trade  /  `GOLD.TRADES.FCT_TRADE_COLD` updated after the next hourly publish  / 
SELECT trade_event_id,notional_usd,change_seq FROM GOLD.TRADES.FCT_TRADE_COLD WHERE trade_event_id='T9';
