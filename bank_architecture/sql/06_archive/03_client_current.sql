-- schemachange R__view_dim_client_current.sql
CREATE OR REPLACE SECURE VIEW GOLD.CONFORMED.DIM_CLIENT_CURRENT COPY GRANTS AS
SELECT v.client_key, cur.client_durable_key, cur.survivor_durable_key,
       sv.golden_client_id AS survivor_golden_client_id,
       sv.client_legal_name, sv.segment, sv.billing_entity, sv.lei, sv.tier, sv.is_deleted, sv.is_inferred
FROM GOLD.CONFORMED.DIM_CLIENT v
JOIN GOLD.CONFORMED.DIM_CLIENT cur ON cur.client_durable_key = v.client_durable_key AND cur.is_current
JOIN GOLD.CONFORMED.DIM_CLIENT sv  ON sv.client_durable_key  = cur.survivor_durable_key AND sv.is_current;
