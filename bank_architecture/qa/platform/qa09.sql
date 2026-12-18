--  /  QA-9  /  Same-as merge  /  Map `TRD:A200` to `SF:009`  /  New `DIM_CLIENT` version for `TRD:A200` pointing to survivor; `DIM_CLIENT_CURRENT` shows survivor name for old facts  / 
SELECT * FROM GOLD.CONFORMED.DIM_CLIENT_CURRENT WHERE client_key IN(SELECT client_key FROM OPS.CONTROL.QA29_KEYS);
