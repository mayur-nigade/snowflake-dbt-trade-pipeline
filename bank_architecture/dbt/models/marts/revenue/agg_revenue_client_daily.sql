{{ config(tags=['hourly_trades'],materialized='table') }}
select trade_date business_date,client_key,desk_id,legal_entity_key,fiscal_period,sum(commission_usd) commission_usd, {{ audit_columns() }} from {{ ref('fct_commission_revenue') }} group by 1,2,3,4,5
