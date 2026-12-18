{{ config(materialized='table') }}
select f.fiscal_period,m.business_line,sum(f.commission_usd) commission_usd, {{ audit_columns() }} from {{ pub('fct_commission_revenue') }} f left join {{ ref('seed_desk_map') }} m using(desk_id) group by 1,2
