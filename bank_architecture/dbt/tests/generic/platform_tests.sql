{% test no_overlapping_scd2(model, durable_key, version_key, from_col='valid_from', to_col='valid_to') %}
select a.{{ durable_key }}, a.{{ version_key }}, b.{{ version_key }} as other_version
from {{ model }} a
join {{ model }} b
  on a.{{ durable_key }} = b.{{ durable_key }}
 and a.{{ version_key }} < b.{{ version_key }}            -- every pair once, including equal valid_from
 and a.{{ from_col }} < b.{{ to_col }}
 and b.{{ from_col }} < a.{{ to_col }}
{% endtest %}

{% test no_scd2_gaps(model, durable_key, from_col='valid_from', to_col='valid_to') %}
select {{ durable_key }}, {{ to_col }}, next_from
from (select {{ durable_key }}, {{ to_col }},
             lead({{ from_col }}) over (partition by {{ durable_key }} order by {{ from_col }}) as next_from
      from {{ model }})
where next_from is not null and next_from <> {{ to_col }}
{% endtest %}

{% test exactly_one_current_row(model, key, flag='is_current') %}
select {{ key }} from {{ model }} group by 1 having count_if({{ flag }}) <> 1
{% endtest %}

{% test no_key_in_hot_and_cold(model, key, cold) %}
select h.{{ key }} from {{ model }} h join {{ cold }} c on h.{{ key }} = c.{{ key }}
{% endtest %}

{% test deleted_keys_absent(model, keys, deleted) %}
with tomb as (
  select {{ keys | join(', ') }}, commit_ts, change_seq from {{ deleted }}
  qualify row_number() over (partition by {{ keys | join(', ') }} order by commit_ts desc, change_seq desc) = 1)
select {% for k in keys %}m.{{ k }}{% if not loop.last %}, {% endif %}{% endfor %}
from {{ model }} m join tomb d on {% for k in keys %}m.{{ k }} = d.{{ k }}{% if not loop.last %} and {% endif %}{% endfor %}
where d.commit_ts > m.commit_ts or (d.commit_ts = m.commit_ts and d.change_seq >= m.change_seq)
{% endtest %}

{#- Fact grain: every active SILVER key merged before this run's checkpoint is in the fact once, and nothing else is. -#}
{% test fact_matches_silver_active(model, key, silver, checkpoint_model) %}
{%- set pend = ops_relation('MODEL_CHECKPOINT_PENDING') -%}
with bound as (
  select {% if pend %}coalesce(max(pending_hwm), '9999-12-31'::timestamp_ntz) from {{ pend }}
         where invocation_id = '{{ invocation_id }}' and model_name = '{{ checkpoint_model }}' and clock = 'MERGE'
         {% else %}'9999-12-31'::timestamp_ntz{% endif %} as hwm),
s as (select {{ key }} from {{ silver }} where dw_merged_at <= (select hwm from bound)),
f as (select {{ key }} from {{ model }})
select 'missing_in_fact' as issue, s.{{ key }} from s left join f using ({{ key }}) where f.{{ key }} is null
union all
select 'not_in_silver', f.{{ key }} from f left join {{ silver }} x using ({{ key }}) where x.{{ key }} is null
{% endtest %}

{% test row_count_unchanged_after_join(model, base) %}
select 1 where (select count(*) from {{ model }}) <> (select count(*) from {{ base }})
{% endtest %}
