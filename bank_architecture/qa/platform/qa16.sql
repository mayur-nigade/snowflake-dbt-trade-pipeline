--  /  QA-16  /  dbt outage of 5 days  /  Suspend dbt task 5 days with trades and deletes flowing  /  One run catches up; all deletes applied; Gold equals SILVER  / 
SELECT trade_event_id FROM SILVER.TRADES.TRADE_EVENT_HOT MINUS SELECT trade_event_id FROM GOLD.TRADES.FCT_TRADE_HOT;
