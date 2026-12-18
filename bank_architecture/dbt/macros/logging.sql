{% macro log_invocation_start() -%}
  {%- set tbl = ops_relation('DBT_INVOCATION') -%}
  {%- if tbl is none -%} select 1
  {%- else -%}
  insert into {{ tbl }} (invocation_id, env, command, run_group, args, git_sha, release_tag, started_at, status, merge_hwm_at_start)
  select '{{ invocation_id }}', '{{ target.name }}', '{{ flags.WHICH }}', '{{ var("run_group") }}',
         '{{ tojson(invocation_args_dict) | replace("'", "''") }}',
         '{{ env_var("DBT_GIT_SHA", "n/a") }}', '{{ env_var("DBT_RELEASE_TAG", "n/a") }}',
         current_timestamp(), 'RUNNING',
         (select max(merged_at) from {{ source('ops_cdc', 'merge_run_log') }} where status = 'SUCCESS')
  {%- endif -%}
{%- endmacro %}

{% macro log_dbt_results(results) -%}
  {%- set tbl = ops_relation('DBT_NODE_RESULT') -%}
  {%- if tbl is none or not execute -%} {{ return('select 1') }} {%- endif -%}
  {%- set rows = [] -%}
  {%- for r in results -%}
    {%- set n = r.node -%}
    {%- set meta = n.config.get('meta', {}) or {} -%}
    {%- set ar = r.adapter_response or {} -%}
    {%- set msg = ((r.message or '') | string)[:500] | replace("\\", "\\\\") | replace("'", "''") -%}
    {%- do rows.append("('" ~ invocation_id ~ "','" ~ var('run_group') ~ "','" ~ n.unique_id ~ "','" ~ n.name ~ "','"
         ~ n.resource_type ~ "','" ~ (n.config.materialized or '') ~ "','" ~ (n.database or '') ~ "','"
         ~ (n.schema or '') ~ "','" ~ (n.alias or n.name) ~ "','" ~ (n.relation_name or '') ~ "','"
         ~ (meta.get('read_role') or '') ~ "','" ~ r.status ~ "'," ~ (r.execution_time or 0) ~ ","
         ~ (ar.get('rows_affected') if ar.get('rows_affected') is not none else 'null') ~ ","
         ~ (r.failures if r.failures is not none else 'null') ~ ",'" ~ msg ~ "','" ~ target.name ~ "',"
         ~ ((meta.get('publish', true)) | string | lower) ~ ", current_timestamp())") -%}
  {%- endfor -%}
  {%- for chunk in rows | batch(500) -%}
    {%- do run_query("insert into " ~ tbl ~ " (invocation_id, run_group, unique_id, node_name, resource_type, materialized,"
         ~ " database_name, schema_name, alias, relation_name, read_role, status, execution_time_s, rows_affected,"
         ~ " failures, message, target_name, publish_flag, logged_at) values " ~ chunk | join(',')) -%}
  {%- endfor -%}
  {%- do run_query("insert into " ~ ops_relation('DBT_TEST_FAILURE')
       ~ " (invocation_id, test_unique_id, severity, failures, failure_relation, logged_at)"
       ~ " select invocation_id, unique_id, status, failures, relation_name, current_timestamp() from " ~ tbl
       ~ " where invocation_id = '" ~ invocation_id ~ "' and resource_type = 'test' and status in ('fail', 'warn', 'error')") -%}
  {%- do run_query("update " ~ ops_relation('DBT_INVOCATION') ~ " i set ended_at = current_timestamp(),"
       ~ " status = iff(s.bad = 0, 'SUCCESS', 'FAILED'), models_ok = s.models_ok, models_error = s.models_error,"
       ~ " tests_pass = s.tests_pass, tests_warn = s.tests_warn, tests_error = s.tests_error, skipped = s.skipped"
       ~ " from (select coalesce(count_if(status in ('error', 'fail', 'skipped')),0) bad,"
       ~ " count_if(resource_type = 'model' and status = 'success') models_ok,"
       ~ " count_if(resource_type = 'model' and status = 'error') models_error,"
       ~ " count_if(resource_type = 'test' and status = 'pass') tests_pass,"
       ~ " count_if(resource_type = 'test' and status = 'warn') tests_warn,"
       ~ " count_if(resource_type = 'test' and status in ('fail', 'error')) tests_error,"
       ~ " count_if(status = 'skipped') skipped from " ~ tbl ~ " where invocation_id = '" ~ invocation_id ~ "') s"
       ~ " where i.invocation_id = '" ~ invocation_id ~ "'") -%}
  {{ return('select 1') }}
{%- endmacro %}
