{{ config(materialized='incremental',incremental_strategy='merge',unique_key='cost_centre_key',tmp_relation_type='table',full_refresh=false,tags=['conformed_keys']) }}
with a as (select cost_centre_code,name as cost_centre_name,owner,dbt_valid_from::timestamp_ntz eff,
{{ hash_diff(['name','owner']) }} h from {{ ref('snp_cost_centre') }}
qualify row_number() over(partition by cost_centre_code order by dbt_valid_from desc)=1),
seen as (select cost_centre_code from {{ source('silver_revenue','commission_hot') }} union select cost_centre_code from {{ source('silver_finance','gl_revenue') }} union select cost_centre_code from a),
cur as (
{% if is_incremental() %} select * from {{ this }} where is_current and cost_centre_key<>-1
{% else %} select null::number cost_centre_key,null::varchar cost_centre_code,null::varchar cost_centre_name,null::varchar owner,null::varchar attr_hash,null::timestamp_ntz valid_from,null::timestamp_ntz valid_to,false is_current,false is_inferred where false {% endif %}),
e as (select s.cost_centre_code,a.cost_centre_name,a.owner,a.h,a.eff,c.cost_centre_key old_key,c.valid_from old_from,c.is_inferred old_inferred,c.attr_hash old_hash from seen s left join a using(cost_centre_code) left join cur c using(cost_centre_code) where nullif(trim(s.cost_centre_code),'') is not null),
new_versions as (select {{ key_seq('cost_centre') }}.nextval cost_centre_key,cost_centre_code,coalesce(cost_centre_name,'UNKNOWN - PENDING') cost_centre_name,owner,h attr_hash,iff(old_key is null,'1900-01-01'::timestamp_ntz,eff) valid_from,'9999-12-31'::timestamp_ntz valid_to,true is_current,h is null is_inferred from e where old_key is null or (not old_inferred and h is distinct from old_hash and eff>old_from)),
closed as (select c.cost_centre_key,c.cost_centre_code,c.cost_centre_name,c.owner,c.attr_hash,c.valid_from,e.eff valid_to,false is_current,c.is_inferred from cur c join e on e.old_key=c.cost_centre_key where not e.old_inferred and e.h is distinct from e.old_hash and e.eff>e.old_from),
completed as (select old_key cost_centre_key,cost_centre_code,cost_centre_name,owner,h,old_from,'9999-12-31'::timestamp_ntz,true,false from e where old_key is not null and h is not null and h is distinct from old_hash and (old_inferred or eff<=old_from))
select * from new_versions union all select * from closed union all select * from completed
{% if not is_incremental() %} union all select -1,'UNKNOWN','UNKNOWN',null,null,'1900-01-01'::timestamp_ntz,'9999-12-31'::timestamp_ntz,true,false {% endif %}
