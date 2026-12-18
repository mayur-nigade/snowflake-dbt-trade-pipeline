{{ config(materialized='table') }}
select cycle_id,client_key,billing_plan_id,fiscal_period,sum(billed_usd) billed_usd, {{ audit_columns() }} from {{ ref('fct_research_billing_line') }} group by 1,2,3,4
