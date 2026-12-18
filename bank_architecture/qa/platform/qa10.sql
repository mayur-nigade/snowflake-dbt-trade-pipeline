--  /  QA-10  /  Late SCD2 change  /  Segment change dated before current `valid_from`  /  Applied in place; no overlap; no gap  / 
SELECT a.golden_client_id,a.client_key,b.client_key FROM GOLD.CONFORMED.DIM_CLIENT a JOIN GOLD.CONFORMED.DIM_CLIENT b ON a.golden_client_id=b.golden_client_id AND a.client_key<b.client_key AND a.valid_from<b.valid_to AND b.valid_from<a.valid_to;
