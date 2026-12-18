{{ config(materialized='table') }}
select to_char(read_date,'YYYYMM') cycle_id,client_key,count_if(is_billable) billable_hits, {{ audit_columns() }} from {{ ref('fct_research_readership') }} group by 1,2
