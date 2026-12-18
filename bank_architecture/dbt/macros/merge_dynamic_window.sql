{% macro get_incremental_merge_dynamic_window_sql(arg_dict) %}
  {%- set tgt = arg_dict['target_relation'] -%}
  {%- set tmp = arg_dict['temp_relation'] -%}
  {%- set uk = arg_dict['unique_key'] -%}
  {%- set win = config.get('window_column') -%}
  {%- set ent = config.get('window_log_entity') -%}
  {%- set log_key = config.get('window_log_key', uk) -%}
  {%- set parent = config.get('orphan_parent_key') -%}
  {%- set q -%}
    select to_varchar(min(d), 'YYYY-MM-DD') from (
      select {{ win }} as d from {{ tmp }}
      {%- if ent %}
      union all
      select l.old_event_date
      from {{ source('ops_cdc', 'late_correction_log') }} l
      join (select distinct {{ log_key }} as k from {{ tmp }}) s on s.k = l.key_value
      where l.entity = '{{ ent }}' and l.old_event_date is not null
      {%- endif %}
    )
  {%- endset -%}
  {%- set min_d = run_query(q).columns[0].values()[0] -%}
  {%- set preds = (arg_dict['incremental_predicates'] or []) | list -%}
  {%- if parent -%}
    {# Parent fee correction may have changed the grain; never prune away its old row. #}
  {%- elif min_d is none -%}
    {%- do preds.append("DBT_INTERNAL_DEST." ~ win ~ " > '9999-12-30'::date") -%}
  {%- else -%}
    {%- do preds.append("DBT_INTERNAL_DEST." ~ win ~ " >= '" ~ min_d ~ "'::date") -%}
  {%- endif -%}
  {%- do arg_dict.update({'incremental_predicates': preds}) -%}
  {%- set sql = get_incremental_merge_sql(arg_dict) -%}
  {%- if parent and min_d is not none -%}
    {%- set sql = sql ~ ";\ndelete from " ~ tgt ~ " t using (select distinct " ~ parent ~ " from " ~ tmp ~ ") p"
        ~ " where t." ~ parent ~ " = p." ~ parent
        ~ " and not exists (select 1 from " ~ tmp ~ " s where s." ~ uk ~ " = t." ~ uk ~ ")" -%}
  {%- endif -%}
  {{ return(sql) }}
{% endmacro %}
