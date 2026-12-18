{{ config(materialized='table') }}
select to_char(read_date,'YYYY-MM') month,r.analyst_id,count(*) hits, {{ audit_columns() }} from {{ ref('fct_research_readership') }} f left join {{ ref('dim_research_report') }} r using(report_id) group by 1,2
