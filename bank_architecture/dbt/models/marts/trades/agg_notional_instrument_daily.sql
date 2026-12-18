{{ config(tags=['hourly_trades'],materialized='table') }}
select f.trade_date,i.instrument_class,f.desk_id,sum(f.notional_usd) notional_usd, {{ audit_columns() }} from {{ ref('fct_trade_hot') }} f join {{ ref('dim_instrument') }} i using(instrument_key) group by 1,2,3
