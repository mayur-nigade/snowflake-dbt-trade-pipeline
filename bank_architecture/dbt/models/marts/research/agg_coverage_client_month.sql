{{ config(materialized='table') }}
select to_char(event_date,'YYYY-MM') month,owner_id,account_id,count(*) coverage_count, {{ audit_columns() }} from {{ ref('stg_salesforce__coverage') }} group by 1,2,3
