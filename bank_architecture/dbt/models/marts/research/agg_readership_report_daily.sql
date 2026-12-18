{{ config(materialized='table') }}
select read_date,report_id,channel,count(*) hits,count_if(is_billable) billable_hits, {{ audit_columns() }} from {{ ref('fct_research_readership') }} group by 1,2,3
