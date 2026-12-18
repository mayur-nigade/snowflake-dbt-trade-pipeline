--  /  QA-7  /  Inferred client completed  /  Trade for unknown account; attributes next day  /  Same `client_key` before and after; `is_inferred` false; no fact updated  / 
SELECT golden_client_id,client_key,is_inferred,inferred_resolved_at FROM GOLD.CONFORMED.DIM_CLIENT WHERE golden_client_id='TRD:A200';
