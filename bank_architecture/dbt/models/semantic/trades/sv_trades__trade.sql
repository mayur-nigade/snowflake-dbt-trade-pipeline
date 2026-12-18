{{ config(schema='TRADES',alias='SV_TRADES_TRADE',meta={'read_role':'TRADES_READ'}) }}
select trade_event_id,trade_date,desk_id,client_key,notional_usd,fees_usd from {{ pub('fct_trade_hot') }}
