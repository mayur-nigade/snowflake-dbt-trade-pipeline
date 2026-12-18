-- models/marts/conformed/dim_client.sql
{{ config(materialized='incremental', incremental_strategy='merge', unique_key='client_key',
          tmp_relation_type='table', full_refresh=false, alias='DIM_CLIENT', tags=['conformed_keys'],
          meta={'read_role': 'CLIENT_READ'}, pre_hook=["{{ capture_checkpoint('MERGE') }}"]) }}
{%- set lb = ckpt_lower_bound('MERGE') -%}
with xref as (select source_client_id, golden_client_id, updated_at from {{ ref('int_client__xref') }}),
seen as (select golden_client_id from {{ ref('int_client__fact_keys_seen') }}),
surv as (select * from {{ ref('int_client__survivorship') }}),
cur as (
  {% if is_incremental() %}
  select * from {{ this }} where is_current and client_key <> -1
  {% else %}
  select null::number client_key, null::number client_durable_key, null::varchar golden_client_id,
         null::varchar survivor_golden_client_id, null::varchar client_legal_name, null::varchar segment,
         null::varchar billing_entity, null::varchar lei, null::varchar tier, null::boolean is_deleted,
         null::boolean is_inferred, null::varchar attr_hash, null::timestamp_ntz valid_from,
         null::timestamp_ntz inferred_created_at, null::timestamp_ntz inferred_resolved_at
  where false
  {% endif %}
),
target_state as (     -- attributes wanted now; a golden id merged into another takes its survivor's attributes
  select s.golden_client_id, s.golden_client_id as survivor_golden_client_id, s.client_legal_name, s.segment,
         s.billing_entity, s.lei, s.tier, s.is_deleted, s.attr_effective_ts
  from surv s
  union all
  select c.golden_client_id, x.golden_client_id, s.client_legal_name, s.segment, s.billing_entity, s.lei, s.tier,
         s.is_deleted, greatest(s.attr_effective_ts, x.updated_at)
  from cur c
  join xref x on x.source_client_id = c.golden_client_id and x.golden_client_id <> c.golden_client_id
  join surv s on s.golden_client_id = x.golden_client_id
),
ts as (
  select t.*, {{ hash_diff(['survivor_golden_client_id', 'client_legal_name', 'segment', 'billing_entity',
                           'lei', 'tier', 'is_deleted']) }} as attr_hash
  from target_state t
),
cand as (             -- golden ids to evaluate in this run
  select golden_client_id from seen where golden_client_id not in (select golden_client_id from cur)   -- first sight
  union
  select golden_client_id from ts                                    -- changed
  union
  select golden_client_id from cur where is_inferred                                                    -- still pending
),
ev as (
  select c.golden_client_id, t.golden_client_id is not null as has_attrs, t.survivor_golden_client_id,
         t.client_legal_name, t.segment, t.billing_entity, t.lei, t.tier, t.is_deleted, t.attr_hash, t.attr_effective_ts,
         d.client_key as cur_key, d.client_durable_key as cur_durable, d.valid_from as cur_from,
         d.is_inferred as cur_inferred, d.attr_hash as cur_hash,
         d.inferred_created_at as cur_inferred_at, d.inferred_resolved_at as cur_resolved_at
  from cand c
  left join ts t  on t.golden_client_id = c.golden_client_id
  left join cur d on d.golden_client_id = c.golden_client_id
),
keyed as (            -- only first sight and real changes draw a key; the temp table is built once, so keys are stable
  select ev.*, {{ key_seq('client') }}.nextval as new_key
  from ev
  where cur_key is null
     or (has_attrs and not cur_inferred and attr_hash <> cur_hash and attr_effective_ts > cur_from)
),
versions as (
  -- 1. first sight (real or inferred), valid from 1900-01-01
  select new_key as client_key, new_key as client_durable_key, golden_client_id,
         coalesce(survivor_golden_client_id, golden_client_id) as survivor_golden_client_id,
         iff(has_attrs, client_legal_name, 'UNKNOWN - PENDING') as client_legal_name,
         segment, billing_entity, lei, tier, coalesce(is_deleted, false) as is_deleted,
         not has_attrs as is_inferred, attr_hash,
         '1900-01-01'::timestamp_ntz as valid_from, '9999-12-31'::timestamp_ntz as valid_to, true as is_current,
         iff(has_attrs, null, current_timestamp())::timestamp_ntz as inferred_created_at,
         null::timestamp_ntz as inferred_resolved_at
  from keyed where cur_key is null
  union all
  -- 2. new version after a real change: new key, same durable key
  select new_key, cur_durable, golden_client_id, survivor_golden_client_id, client_legal_name, segment, billing_entity,
         lei, tier, is_deleted, false, attr_hash, attr_effective_ts, '9999-12-31'::timestamp_ntz, true,
         cur_inferred_at, cur_resolved_at
  from keyed where cur_key is not null
  union all
  -- 3. close the previous version (same key)
  select d.client_key, d.client_durable_key, d.golden_client_id, d.survivor_golden_client_id, d.client_legal_name,
         d.segment, d.billing_entity, d.lei, d.tier, d.is_deleted, d.is_inferred, d.attr_hash,
         d.valid_from, k.attr_effective_ts, false, d.inferred_created_at, d.inferred_resolved_at
  from keyed k join cur d on d.client_key = k.cur_key
  union all
  -- 4. inferred member completed in place, or 5. correction dated at or before the current version start
  select cur_key, cur_durable, golden_client_id, survivor_golden_client_id, client_legal_name, segment, billing_entity,
         lei, tier, is_deleted, false, attr_hash, cur_from, '9999-12-31'::timestamp_ntz, true,
         cur_inferred_at, iff(cur_inferred, current_timestamp()::timestamp_ntz, cur_resolved_at)
  from ev
  where has_attrs and cur_key is not null and attr_hash is distinct from cur_hash
    and (cur_inferred or attr_effective_ts <= cur_from)
),
durable as (          -- durable key of every golden id's current row, including rows created in this run
  select golden_client_id, max(client_durable_key) as client_durable_key
  from (select golden_client_id, client_durable_key from cur
        union all select golden_client_id, client_durable_key from versions where is_current)
  group by 1
)
select v.client_key, v.client_durable_key, v.golden_client_id, v.survivor_golden_client_id,
       coalesce(s.client_durable_key, v.client_durable_key) as survivor_durable_key,
       v.client_legal_name, v.segment, v.billing_entity, v.lei, v.tier, v.is_deleted, v.is_inferred, v.attr_hash,
       v.valid_from, v.valid_to, v.is_current, v.inferred_created_at, v.inferred_resolved_at,
       {{ audit_columns() }}
from versions v
left join durable s on s.golden_client_id = v.survivor_golden_client_id
{% if not is_incremental() %}
union all
select -1, -1, 'UNKNOWN', 'UNKNOWN', -1, 'UNKNOWN', null, null, null, null, false, false, null,
       '1900-01-01'::timestamp_ntz, '9999-12-31'::timestamp_ntz, true, null, null, {{ audit_columns() }}
{% endif %}
