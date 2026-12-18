{{ config(materialized='table') }}
select year(business_date) budget_year,golden_client_id,sum(budget_usd) budget_usd, {{ audit_columns() }} from {{ ref('stg_finance__research_budget') }} group by 1,2
