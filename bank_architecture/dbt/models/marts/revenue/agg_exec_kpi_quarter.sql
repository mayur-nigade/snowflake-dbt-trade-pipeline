{{ config(materialized='table') }}
select d.fiscal_quarter,m.business_line,m.region,sum(f.commission_usd) commission_usd, {{ audit_columns() }} from {{ pub('fct_commission_revenue') }} f join {{ ref('dim_date') }} d on d.calendar_date=f.trade_date left join {{ ref('seed_desk_map') }} m on m.desk_id=f.desk_id group by 1,2,3
