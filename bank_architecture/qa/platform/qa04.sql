--  /  QA-4  /  Out-of-order arrival in one batch  /  Update (seq 20) and insert (seq 10) of one key in the same batch  /  SILVER holds seq 20  / 
SELECT trade_event_id,change_seq FROM SILVER.TRADES.TRADE_EVENT_HOT WHERE trade_event_id='T1';
