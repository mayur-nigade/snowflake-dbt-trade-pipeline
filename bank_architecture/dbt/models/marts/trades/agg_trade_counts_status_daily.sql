{{ config(tags=['hourly_trades'],materialized='table') }}
select trade_date,desk_id,event_type,count(*) trade_count, {{ audit_columns() }} from {{ ref('fct_trade_hot') }} group by 1,2,3
