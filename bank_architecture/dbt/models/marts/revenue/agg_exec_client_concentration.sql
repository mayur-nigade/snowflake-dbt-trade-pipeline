{{ config(materialized='table') }}
select d.fiscal_quarter,client_key,sum(commission_usd) commission_usd, {{ audit_columns() }} from {{ pub('fct_commission_revenue') }} f join {{ ref('dim_date') }} d on d.calendar_date=f.trade_date group by 1,2
