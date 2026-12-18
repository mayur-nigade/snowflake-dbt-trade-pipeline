--  /  QA-13  /  Stale stream  /  TEST table with 1-day retention and extension 0; let the stream go stale  /  `SP_RECOVER_STREAM` replays; SILVER equals the expected state  / 
SHOW STREAMS LIKE 'TRADE_EVENT_STREAM' IN SCHEMA RAW.TRADES; CALL OPS.CONTROL.SP_RECOVER_STREAM('TRADE_EVENT');
