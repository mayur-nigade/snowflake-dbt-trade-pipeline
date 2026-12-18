INSERT INTO RAW.TRADES.TRADE_EVENT (trade_event_id,trade_id,event_type,client_account_id,instrument_id,desk_code,legal_entity_code,trade_date,trade_ts,qty,px,ccy,notional,fees,commit_ts,change_seq,op,src_file,src_row,load_ts) SELECT column1,column2,column3,column4,column5,column6,column7,column8::date,column9::timestamp_ntz,column10,column11,column12,column13,column14,column15::timestamp_ntz,column16,column17,column18,column19,SYSDATE() FROM VALUES
('T1','T1','ORDER','A100','INST-1','D1','LE1','2026-12-16','2026-12-16 09:00:00',1,100,'USD',100,0,'2026-12-16 09:10:01',101,'I','QA29/101',1,'2026-12-18 00:00:00'),
('T2','T2','ORDER','A200','INST-1','D1','LE1','2026-12-16','2026-12-16 09:00:00',1,250,'USD',250,0,'2026-12-16 09:12:00',102,'I','QA29/102',1,'2026-12-18 00:00:00'),
('T3','T3','ORDER','A100','INST-1','D1','LE1','2026-12-16','2026-12-16 09:00:00',1,75,'USD',75,0,'2026-12-16 09:15:00',103,'I','QA29/103',1,'2026-12-18 00:00:00'),
('T1','T1','ORDER','A100','INST-1','D1','LE1','2026-12-16','2026-12-16 09:00:00',1,110,'USD',110,0,'2026-12-16 09:20:00',105,'U','QA29/105',1,'2026-12-18 00:00:00'),
('T3','T3','ORDER','A100','INST-1','D1','LE1','2026-12-16','2026-12-16 09:00:00',1,75,'USD',75,0,'2026-12-16 09:30:00',107,'D','QA29/107',1,'2026-12-18 00:00:00');
CALL OPS.CONTROL.SP_CDC_MERGE_GROUP('TRADES');
