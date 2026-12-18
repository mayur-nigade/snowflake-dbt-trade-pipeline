{{ config(materialized='table') }}
select business_date,owner,age_bucket,count(*) breaks,sum(amount_diff) amount_diff, {{ audit_columns() }} from {{ ref('fct_recon_break') }} group by 1,2,3
