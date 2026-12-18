--  /  QA-8  /  Blank vs unmapped key  /  Trade with blank account; trade whose dimension row was removed by hand  /  Blank → `-1`; removed row → run fails on `not_null`, nothing published  / 
SELECT * FROM GOLD_BUILD.TRADES.FCT_TRADE_HOT WHERE client_key IS NULL;
