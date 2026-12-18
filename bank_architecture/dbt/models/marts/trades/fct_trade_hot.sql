-- models/marts/trades/fct_trade_hot.sql
{{ config(
    materialized='incremental', incremental_strategy='merge_dynamic_window', unique_key='trade_event_id',
    window_column='trade_date', window_log_entity='TRADE_EVENT', tmp_relation_type='table',
    alias='FCT_TRADE_HOT', cluster_by=['trade_date', 'desk_id'], full_refresh=false,
    meta={'read_role': 'TRADES_READ'},
    pre_hook=["{{ capture_checkpoint('MERGE') }}"],
    post_hook=["{{ delete_cdc_keys(['trade_event_id'], source('silver_trades', 'trade_event_deleted')) }}",
               "{{ delete_relocated_rows('trade_event_id', 'trade_date', 'TRADE_EVENT') }}"]
) }}
with changed as (
    select * from {{ ref('stg_trades__trade_event') }}
    where {{ incremental_window('dw_merged_at') }}
),
{% if is_incremental() %}
fx_restate as (
    select s.*
    from {{ ref('stg_trades__trade_event') }} s
    join (select trade_event_id from {{ this }}
          where trade_date >= dateadd(day, -{{ var('fx_restate_days') }}, current_date)
            and notional_ccy <> 'USD'
            and (fx_rate_date is null or fx_rate_date < trade_date)) r using (trade_event_id)
    where s.trade_date >= dateadd(day, -{{ var('fx_restate_days') }}, current_date)
),
{% endif %}
ev as (
    select * from changed
    {% if is_incremental() %} union select * from fx_restate {% endif %}
),
x as (select source_client_id, golden_client_id from {{ ref('int_client__xref') }})
select
    ev.trade_event_id, ev.trade_id, ev.event_type, ev.trade_date, ev.trade_ts_utc,
    case when nullif(trim(ev.client_id), '') is null then -1 else c.client_key end                 as client_key,
    case when nullif(trim(ev.instrument_id), '') is null then -1 else i.instrument_key end         as instrument_key,
    ev.desk_id,
    case when nullif(trim(ev.legal_entity_code), '') is null then -1 else le.legal_entity_key end  as legal_entity_key,
    ev.quantity, ev.price, ev.notional_ccy, ev.notional_local,
    round(ev.notional_local * fx.rate_to_usd, 2) as notional_usd,
    round(ev.fees_local * fx.rate_to_usd, 2)     as fees_usd,
    fx.rate_date                                 as fx_rate_date,
    ev.commit_ts, ev.change_seq, ev.dw_merged_at as src_merged_at,
    {{ audit_columns() }}
from ev
left join x on x.source_client_id = 'TRD:' || ev.client_id
{{ pit_join(ref('dim_client'), 'c', 'x.golden_client_id', 'golden_client_id', 'ev.trade_ts_utc') }}
{{ pit_join(ref('dim_instrument'), 'i', 'ev.instrument_id', 'instrument_id', 'ev.trade_ts_utc') }}
{{ pit_join(ref('dim_legal_entity'), 'le', 'ev.legal_entity_code', 'legal_entity_code', 'ev.trade_date') }}
left join {{ ref('int_finance__fx_daily') }} fx on fx.ccy = ev.notional_ccy and fx.calendar_date = ev.trade_date
