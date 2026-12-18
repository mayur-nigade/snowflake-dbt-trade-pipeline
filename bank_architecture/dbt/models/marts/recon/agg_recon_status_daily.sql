{{ config(materialized='table') }}
select business_date,'REVENUE_GL' tie_out,status,count(*) checks, {{ audit_columns() }} from {{ ref('fct_revenue_gl_recon') }} group by 1,2,3
