{{ config(materialized='table') }}
select entity,year(event_date) archive_year,'COLD' tier,sum(rows_moved) rows_moved, {{ audit_columns() }} from {{ ref('fct_archive_audit') }} group by 1,2,3
