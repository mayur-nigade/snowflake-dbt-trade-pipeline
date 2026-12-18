{% macro generate_schema_name(custom_schema_name, node) -%}
  {%- set custom = (custom_schema_name or target.schema) | trim | upper -%}
  {%- if target.name == 'dev' -%} {{ target.schema }}_{{ custom }}
  {%- elif target.name == 'ci' -%} {{ ci_layer(node) }}_{{ custom }}
  {%- else -%} {{ custom }}
  {%- endif -%}
{%- endmacro %}

{% macro ci_layer(node) -%}
  {%- if node.resource_type in ['seed', 'snapshot'] -%} SILVER
  {%- elif node.resource_type == 'test' -%} GOLD
  {%- elif node.fqn | length > 1 and node.fqn[1] in ['staging', 'intermediate', 'vault'] -%} SILVER
  {%- elif node.fqn | length > 1 and node.fqn[1] == 'semantic' -%} SEMANTIC
  {%- else -%} GOLD
  {%- endif -%}
{%- endmacro %}

{% macro generate_database_name(custom_database_name, node) -%}
  {%- set db = (custom_database_name or target.database) | trim | upper -%}
  {%- if target.name == 'ci' -%} CI_MR{{ env_var('CI_MERGE_REQUEST_IID') }}
  {%- elif target.name in ['test', 'prod'] and db == 'GOLD' and not is_direct_to_gold(node) -%} GOLD_BUILD
  {%- else -%} {{ db }}
  {%- endif -%}
{%- endmacro %}

{% macro is_direct_to_gold(node) -%}
  {#- dynamic tables live in GOLD and read published tables through pub() -#}
  {{ return(node.fqn | length > 2 and node.fqn[1] == 'marts' and node.fqn[2] == 'dynamic') }}
{%- endmacro %}

{% macro ops_relation(table) -%}
  {%- if target.name in ['test', 'prod'] -%} {{ return('OPS.DBT.' ~ table) }}
  {%- elif target.name == 'ci' -%} {{ return('CI_MR' ~ env_var('CI_MERGE_REQUEST_IID') ~ '.OPS_DBT.' ~ table) }}
  {%- else -%} {{ return(none) }}
  {%- endif -%}
{%- endmacro %}

{% macro key_seq(name) -%} OPS.CONTROL.SEQ_{{ name | upper }}_KEY {%- endmacro %}

{% macro pub(model_name, v=none) -%}
  {%- set r = ref(model_name, v=v) if v is not none else ref(model_name) -%}
  {%- if target.name in ['test', 'prod'] and var('run_group') != 'bootstrap' and (r.database or '') | upper == 'GOLD_BUILD' -%}
    {{ return(r.incorporate(path={'database': 'GOLD'})) }}
  {%- else -%}
    {{ return(r) }}
  {%- endif -%}
{%- endmacro %}
