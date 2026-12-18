-- models/semantic/revenue/sv_revenue__client_daily.sql
{{ config(alias='SV_REVENUE_CLIENT_DAILY', meta={'read_role': 'REVENUE_READ'}) }}
select a.business_date, d.fiscal_period, c.client_legal_name as client_name, c.segment,
       a.desk_id, le.legal_entity_name, a.commission_usd
from {{ pub('agg_revenue_client_daily') }} a
join {{ pub('dim_date') }} d on d.calendar_date = a.business_date
join {{ source('gold_conformed', 'dim_client_current') }} c on c.client_key = a.client_key
join {{ pub('dim_legal_entity') }} le on le.legal_entity_key = a.legal_entity_key
