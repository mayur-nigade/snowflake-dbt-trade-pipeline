CREATE TABLE IF NOT EXISTS OPS.CONTROL.QA29_KEYS(trade_event_id VARCHAR,client_key NUMBER);
INSERT INTO OPS.CONTROL.QA29_KEYS SELECT trade_event_id,client_key FROM GOLD.TRADES.FCT_TRADE_HOT WHERE trade_event_id='T2';
INSERT INTO RAW.CRM.ACCOUNT (account_id,name,segment__c,tier__c,billing_country,owner_id,is_deleted,last_modified_date,event_date,commit_ts,change_seq,op,src_file,src_row,load_ts)
SELECT '0015','Northwind Capital LLP','AM','1','GB','QA',FALSE,'2026-12-17 01:00:00'::timestamp_ntz,'2026-12-17'::date,'2026-12-17 01:00:00'::timestamp_ntz,1,'I','QA29/r3',1,SYSDATE();
INSERT INTO RAW.CRM.SAME_AS (source_client_id,master_client_id,match_method,confidence,approved_by,approved_at,event_date,commit_ts,change_seq,op,src_file,src_row,load_ts)
SELECT 'TRD:A200','SF:0015','SAME_AS',1,'QA','2026-12-17 01:01:00'::timestamp_ntz,'2026-12-17'::date,'2026-12-17 01:01:00'::timestamp_ntz,1,'I','QA29/r3',2,SYSDATE();
CALL OPS.CONTROL.SP_CDC_MERGE_GROUP('SALESFORCE');
