{% macro audit_columns() -%}
  current_timestamp()::timestamp_ntz as dw_load_ts,
  '{{ invocation_id }}' as dw_invocation_id,
  '{{ model.name }}' as dw_model
{%- endmacro %}

{#- Two clocks: MERGE = SILVER dw_merged_at (default); LOAD = dw_load_ts of a Gold model read by an aggregate. -#}
{% macro ckpt_lower_bound(clock='MERGE', model_name=none) -%}
  {%- set name = model_name or model.name -%}
  {%- if not execute or target.name == 'dev' -%} {{ return("'1900-01-01'::timestamp_ntz") }} {%- endif -%}
  {%- set q -%}
    select to_varchar(dateadd(day, -{{ var('lookback_days') }}, committed_hwm), 'YYYY-MM-DD HH24:MI:SS.FF6')
    from OPS.DBT.MODEL_CHECKPOINT where model_name = '{{ name }}' and clock = '{{ clock }}'
  {%- endset -%}
  {%- set rows = run_query(q).rows -%}
  {%- set v = rows[0][0] if rows | length > 0 and rows[0][0] is not none else '1900-01-01 00:00:00' -%}
  {{ return("'" ~ v ~ "'::timestamp_ntz") }}
{%- endmacro %}

{% macro incremental_window(col='dw_merged_at', clock='MERGE') -%}
  {%- if is_incremental() -%} {{ col }} > {{ ckpt_lower_bound(clock) }} {%- else -%} true {%- endif -%}
{%- endmacro %}

{#- Pre-hook: record the high-water mark this run will reach. Promoted by SP_PUBLISH only after the run group is green. -#}
{% macro capture_checkpoint(clock='MERGE', hwm_sql=none) -%}
  {%- set tbl = ops_relation('MODEL_CHECKPOINT_PENDING') -%}
  {%- if tbl is none -%} select 1
  {%- else -%}
  {%- set default_sql = "select max(merged_at) from " ~ source('ops_cdc', 'merge_run_log') ~ " where status = 'SUCCESS'" -%}
  insert into {{ tbl }} (invocation_id, run_group, model_name, clock, pending_hwm, captured_at)
  select '{{ invocation_id }}', '{{ var("run_group") }}', '{{ model.name }}', '{{ clock }}',
         ({{ hwm_sql or default_sql }}), current_timestamp()
  {%- endif -%}
{%- endmacro %}
