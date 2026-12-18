--  /  QA-3  /  Delete, re-insert, delete  /  Three changes for one key over three runs  /  One tombstone per delete; key absent at the end; replay of the middle insert is `BLOCKED`  / 
SELECT trade_event_id,COUNT(*) tombstones FROM SILVER.TRADES.TRADE_EVENT_DELETED GROUP BY 1;
