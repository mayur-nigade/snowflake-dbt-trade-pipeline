{{ config(materialized='table') }}
select to_char(dw_merged_at,'YYYY-MM') month,entity,new_tier,count(*) corrections, {{ audit_columns() }} from {{ source('ops_cdc','late_correction_log') }} group by 1,2,3
