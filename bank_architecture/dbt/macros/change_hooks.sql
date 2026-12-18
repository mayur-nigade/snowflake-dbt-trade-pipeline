{% macro delete_cdc_keys(keys, deleted_rel) -%}
  {%- set keys = [keys] if keys is string else keys -%}
  delete from {{ this }} t using (
      select {{ keys | join(', ') }}, commit_ts, change_seq
      from {{ deleted_rel }}
      where dw_merged_at > {{ ckpt_lower_bound('MERGE') }}
      qualify row_number() over (partition by {{ keys | join(', ') }} order by commit_ts desc, change_seq desc) = 1
  ) d
  where {% for k in keys %}t.{{ k }} = d.{{ k }} and {% endfor -%}
        (d.commit_ts > t.commit_ts or (d.commit_ts = t.commit_ts and d.change_seq >= t.change_seq))
{%- endmacro %}

{#- Rows whose key now lives in the cold tier, or at another date in a date-partitioned rebuild. -#}
{% macro delete_relocated_rows(key, date_col, entity) -%}
  delete from {{ this }} t using (
      select key_value, old_event_date, new_event_date, new_tier, commit_ts, change_seq
      from {{ source('ops_cdc', 'late_correction_log') }}
      where entity = '{{ entity }}' and dw_merged_at > {{ ckpt_lower_bound('MERGE') }}
      qualify row_number() over (partition by key_value order by commit_ts desc, change_seq desc) = 1
  ) m
  where t.{{ key }} = m.key_value
    and (m.new_tier = 'COLD' or (m.new_tier = 'HOT' and t.{{ date_col }} = m.old_event_date
                                 and t.{{ date_col }} <> m.new_event_date))
    and (m.commit_ts > t.commit_ts or (m.commit_ts = t.commit_ts and m.change_seq >= t.change_seq))
{%- endmacro %}

{#- Aggregates: dates that lost all their fact rows are not in the delete+insert batch, so remove them here. -#}
{% macro purge_empty_dates(date_col, fact_rel, fact_date_col, deleted_rel, entity) -%}
  delete from {{ this }} a
  where a.{{ date_col }} in (
          select event_date from {{ deleted_rel }} where dw_merged_at > {{ ckpt_lower_bound('MERGE') }}
          union
          select old_event_date from {{ source('ops_cdc', 'late_correction_log') }}
          where entity = '{{ entity }}' and dw_merged_at > {{ ckpt_lower_bound('MERGE') }})
    and not exists (select 1 from {{ fact_rel }} f where f.{{ fact_date_col }} = a.{{ date_col }})
{%- endmacro %}
