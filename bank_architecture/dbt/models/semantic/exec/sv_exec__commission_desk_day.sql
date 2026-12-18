-- models/semantic/exec/sv_exec__commission_desk_day.sql
{{ config(alias='SV_EXEC_COMMISSION_DESK_DAY', schema='EXEC', meta={'read_role': 'EXEC_READ'}) }}
select a.trade_date, a.desk_id, dm.business_line, dm.region, le.legal_entity_name,
       a.commission_usd, a.commission_records
from {{ pub('agg_exec_commission_desk_day') }} a
join {{ ref('seed_desk_map') }} dm on dm.desk_id = a.desk_id
join {{ pub('dim_legal_entity') }} le on le.legal_entity_key = a.legal_entity_key
