-- models/staging/trades/stg_trades__trade_event.sql
with src as (select * from {{ source('silver_trades', 'trade_event_hot') }})
select
    trade_event_id::varchar                                   as trade_event_id,
    trade_id::varchar                                         as trade_id,
    upper(event_type)                                         as event_type,
    client_account_id::varchar                                as client_id,
    instrument_id::varchar                                    as instrument_id,
    desk_code::varchar                                        as desk_id,
    legal_entity_code::varchar                                as legal_entity_code,
    trade_date::date                                          as trade_date,
    convert_timezone('America/New_York', 'UTC', trade_ts)::timestamp_ntz as trade_ts_utc,
    qty::number(38,4)                                         as quantity,
    px::number(38,8)                                          as price,
    upper(ccy)                                                as notional_ccy,
    notional::number(38,2)                                    as notional_local,
    fees::number(38,2)                                        as fees_local,
    commit_ts, change_seq, dw_merged_at
from src
