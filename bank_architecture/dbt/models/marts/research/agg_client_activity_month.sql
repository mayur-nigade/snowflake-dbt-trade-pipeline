{{ config(materialized='table') }}
select to_char(read_date,'YYYY-MM') month,client_key,count(*) hits, {{ audit_columns() }} from {{ ref('fct_research_readership') }} group by 1,2
