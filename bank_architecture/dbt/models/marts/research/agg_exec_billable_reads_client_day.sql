{{ config(materialized='table') }}
select read_date,client_key,count_if(is_billable) billable_reads, {{ audit_columns() }} from {{ ref('fct_research_readership') }} group by 1,2
