{% macro set_query_tag() -%}
  {%- set original = get_current_query_tag() -%}
  {%- set tag = {'app': 'dbt', 'project': project_name, 'model': model.name if model else 'n/a',
                 'domain': (model.fqn[1] if model and model.fqn | length > 1 else 'n/a'),
                 'run_group': var('run_group'), 'target': target.name, 'invocation': invocation_id} -%}
  {%- do run_query("alter session set query_tag = '" ~ (tojson(tag) | replace("'", "''")) ~ "'") -%}
  {{ return(original) }}
{%- endmacro %}

{% macro grant_db_role() -%}
  {%- set role = config.get('meta', {}).get('read_role') -%}
  {%- set mat = model.config.materialized -%}
  {%- set db = (this.database or '') | upper -%}
  {%- set kind = {'view': 'view', 'dynamic_table': 'dynamic table'}.get(mat, 'table') -%}
  {%- if role and mat != 'ephemeral' and target.name in ['test', 'prod']
        and (db in ['SILVER', 'SEMANTIC'] or (db == 'GOLD' and mat == 'dynamic_table')) -%}
    grant select on {{ kind }} {{ this }} to database role {{ db }}.{{ role }}
  {%- else -%} select 1 {%- endif -%}
{%- endmacro %}

{% macro apply_column_tags() -%}
  {%- set mat = model.config.materialized -%}
  {%- if not execute or not var('enable_governance',false) or mat in ['ephemeral', 'dynamic_table'] -%} {{ return('select 1') }} {%- endif -%}
  {%- set kind = 'view' if mat == 'view' else 'table' -%}
  {%- for col_name, col in model.columns.items() -%}
    {%- for tag in ['pii_level', 'commercial_level'] if col.meta.get(tag) -%}
      {%- do run_query("alter " ~ kind ~ " " ~ this ~ " modify column " ~ col_name
           ~ " set tag GOVERNANCE.TAGS." ~ tag | upper ~ " = '" ~ col.meta[tag] ~ "'") -%}
    {%- endfor -%}
  {%- endfor -%}
  {{ return('select 1') }}
{%- endmacro %}
