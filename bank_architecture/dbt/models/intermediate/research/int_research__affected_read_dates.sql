-- int_research__affected_read_dates (table, transient): every read_date whose rows must be rebuilt in this run
{{ config(materialized='table', transient=true, pre_hook=["{{ capture_checkpoint('MERGE') }}"]) }}
{%- set lb = ckpt_lower_bound('MERGE') -%}
select distinct read_date from (
  select read_date from {{ ref('stg_readership__read_hit') }} where dw_merged_at > {{ lb }}            -- new and changed hits
  union all
  select old_event_date from {{ source('ops_cdc', 'late_correction_log') }}
  where entity = 'READ_HIT' and dw_merged_at > {{ lb }}                                                -- dates hits moved away from
  union all
  select event_date from {{ source('silver_readership', 'read_hit_deleted') }} where dw_merged_at > {{ lb }}  -- deleted hits
  union all
  select d.calendar_date                                                                                -- entitlement changes restate billing
  from {{ ref('stg_readership__contact_entitlement') }} e
  join {{ ref('seed_fiscal_calendar') }} d
    on d.calendar_date >= greatest(e.valid_from, dateadd(day, -400, current_date))
   and d.calendar_date <  least(e.valid_to, current_date + 1)
  where e.dw_merged_at > {{ lb }}
) where read_date is not null
