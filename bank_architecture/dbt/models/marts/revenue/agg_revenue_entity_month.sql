{{ config(tags=['hourly_trades'],materialized='table') }}
select fiscal_period,legal_entity_key,gl_account_key,sum(commission_usd) commission_usd, {{ audit_columns() }} from {{ ref('fct_commission_revenue') }} group by 1,2,3
