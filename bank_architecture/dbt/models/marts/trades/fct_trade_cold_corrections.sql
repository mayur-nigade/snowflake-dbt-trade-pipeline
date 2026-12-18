-- models/marts/trades/fct_trade_cold_corrections.sql
{{ config(materialized='table', transient=true, alias='FCT_TRADE_COLD_CORRECTIONS', contract={'enforced': false},
          meta={'publish': false}, pre_hook=["{{ capture_checkpoint('MERGE') }}"]) }}
{%- set lb = ckpt_lower_bound('MERGE') -%}
with lg as (     -- latest cold-related event per key since the checkpoint
  select key_value as trade_event_id, old_tier, new_tier, change_kind, old_event_date, new_event_date, commit_ts, change_seq
  from {{ source('ops_cdc', 'late_correction_log') }}
  where entity = 'TRADE_EVENT' and dw_merged_at > {{ lb }} and (new_tier = 'COLD' or old_tier = 'COLD')
  qualify row_number() over (partition by key_value order by commit_ts desc, change_seq desc) = 1
),
cold_now as (    -- current cold version of each key that is in the cold tier now
  select e.* from {{ source('silver_trades', 'trade_event_cold') }} e
  join lg using (trade_event_id)
  where lg.new_tier = 'COLD'
),
x as (select source_client_id, golden_client_id from {{ ref('int_client__xref') }})
select 'UPSERT' as action, least(e.trade_date, coalesce(lg.old_event_date, e.trade_date)) as window_from,
       e.trade_event_id, e.trade_id, upper(e.event_type) as event_type, e.trade_date,
       convert_timezone('America/New_York', 'UTC', e.trade_ts)::timestamp_ntz as trade_ts_utc,
       case when nullif(trim(e.client_account_id), '') is null then -1 else c.client_key end as client_key,
       case when nullif(trim(e.instrument_id), '') is null then -1 else i.instrument_key end as instrument_key,
       e.desk_code as desk_id,
       case when nullif(trim(e.legal_entity_code), '') is null then -1 else le.legal_entity_key end as legal_entity_key,
       e.qty::number(38,4) as quantity, e.px::number(38,8) as price, upper(e.ccy) as notional_ccy,
       e.notional::number(38,2) as notional_local,
       round(e.notional * fx.rate_to_usd, 2) as notional_usd, round(e.fees * fx.rate_to_usd, 2) as fees_usd,
       fx.rate_date as fx_rate_date, e.commit_ts, e.change_seq, e.dw_merged_at as src_merged_at,
       {{ audit_columns() }}
from cold_now e
join lg using (trade_event_id)
left join x on x.source_client_id = 'TRD:' || e.client_account_id
{{ pit_join(ref('dim_client'), 'c', 'x.golden_client_id', 'golden_client_id', "convert_timezone('America/New_York', 'UTC', e.trade_ts)") }}
{{ pit_join(ref('dim_instrument'), 'i', 'e.instrument_id', 'instrument_id', "convert_timezone('America/New_York', 'UTC', e.trade_ts)") }}
{{ pit_join(ref('dim_legal_entity'), 'le', 'e.legal_entity_code', 'legal_entity_code', 'e.trade_date') }}
left join {{ ref('int_finance__fx_daily') }} fx on fx.ccy = upper(e.ccy) and fx.calendar_date = e.trade_date
union all
select 'REMOVE', coalesce(lg.old_event_date, '1900-01-01'::date), lg.trade_event_id,
       null, null, null, null, null, null, null, null, null, null, null, null, null, null, null,
       lg.commit_ts, lg.change_seq, null, {{ audit_columns() }}
from lg
where lg.old_tier = 'COLD' and (lg.new_tier = 'HOT' or lg.change_kind = 'DELETE')
