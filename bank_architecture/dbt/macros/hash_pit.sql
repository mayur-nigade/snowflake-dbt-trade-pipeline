{% macro hash_key(cols) -%}
  sha2(concat_ws('||', {% for c in cols -%}
    upper(trim(coalesce(({{ c }})::varchar, ''))){% if not loop.last %}, {% endif %}
  {%- endfor %}), 256)
{%- endmacro %}

{% macro hash_diff(cols) -%}
  sha2(concat_ws('||', {% for c in cols -%}
    coalesce(trim(({{ c }})::varchar), '^^'){% if not loop.last %}, {% endif %}
  {%- endfor %}), 256)
{%- endmacro %}

{#- fact_key and event_ts are SQL expressions, so the key can come from a mapping table (xref) and the time from the fact. -#}
{% macro pit_join(dim, dim_alias, fact_key, dim_key, event_ts) -%}
  left join {{ dim }} {{ dim_alias }}
    on {{ dim_alias }}.{{ dim_key }} = {{ fact_key }}
   and {{ event_ts }} >= {{ dim_alias }}.valid_from
   and {{ event_ts }} <  {{ dim_alias }}.valid_to
{%- endmacro %}
