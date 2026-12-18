{{ config(tags=['hourly_trades'],materialized='table') }}
select trade_date,date_trunc(hour,trade_ts_utc) trade_hour,desk_id,count(*) trade_count,sum(notional_usd) notional_usd, {{ audit_columns() }} from {{ ref('fct_trade_hot') }} group by 1,2,3
