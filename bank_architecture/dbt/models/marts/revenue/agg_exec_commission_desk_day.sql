-- models/marts/revenue/agg_exec_commission_desk_day.sql   (one of the three executive tables, tagged hourly_trades)
{{ config(materialized='incremental', incremental_strategy='delete+insert', unique_key='trade_date',
          alias='AGG_EXEC_COMMISSION_DESK_DAY', tags=['hourly_trades'], full_refresh=false,
          cluster_by=['trade_date'], meta={'read_role': 'EXEC_READ'},
          pre_hook=["{{ capture_checkpoint('LOAD', 'select max(dw_load_ts) from ' ~ ref('fct_commission_revenue')) }}",
                    "{{ capture_checkpoint('MERGE') }}"],
          post_hook=["{{ purge_empty_dates('trade_date', ref('fct_commission_revenue'), 'trade_date',
                                           source('silver_revenue', 'commission_deleted'), 'COMMISSION') }}"]) }}
{% if is_incremental() %}
with affected as (
  select trade_date from {{ ref('fct_commission_revenue') }} where {{ incremental_window('dw_load_ts', 'LOAD') }}
  union
  select event_date from {{ source('silver_revenue', 'commission_deleted') }}
  where dw_merged_at > {{ ckpt_lower_bound('MERGE') }}
  union
  select old_event_date from {{ source('ops_cdc', 'late_correction_log') }}
  where entity = 'COMMISSION' and dw_merged_at > {{ ckpt_lower_bound('MERGE') }}
)
{% endif %}
select f.trade_date, f.desk_id, f.legal_entity_key,
       sum(f.commission_usd) as commission_usd, count(*) as commission_records,
       {{ audit_columns() }}
from {{ ref('fct_commission_revenue') }} f
{% if is_incremental() %} where f.trade_date in (select trade_date from affected) {% endif %}
group by f.trade_date, f.desk_id, f.legal_entity_key
