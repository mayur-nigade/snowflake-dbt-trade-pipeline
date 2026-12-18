{{ config(materialized='incremental',incremental_strategy='merge',unique_key='contact_key',tmp_relation_type='table',full_refresh=false,tags=['conformed_keys']) }}
with a as (select contact_id,name as contact_name,email,dbt_valid_from::timestamp_ntz eff,
{{ hash_diff(['name','email']) }} h from {{ ref('snp_sf_contact') }}
qualify row_number() over(partition by contact_id order by dbt_valid_from desc)=1),
seen as (select contact_id from {{ source('silver_readership','read_hit_hot') }} union select contact_id from a),
cur as (
{% if is_incremental() %} select * from {{ this }} where is_current and contact_key<>-1
{% else %} select null::number contact_key,null::varchar contact_id,null::varchar contact_name,null::varchar email,null::varchar attr_hash,null::timestamp_ntz valid_from,null::timestamp_ntz valid_to,false is_current,false is_inferred where false {% endif %}),
e as (select s.contact_id,a.contact_name,a.email,a.h,a.eff,c.contact_key old_key,c.valid_from old_from,c.is_inferred old_inferred,c.attr_hash old_hash from seen s left join a using(contact_id) left join cur c using(contact_id) where nullif(trim(s.contact_id),'') is not null),
new_versions as (select {{ key_seq('contact') }}.nextval contact_key,contact_id,coalesce(contact_name,'UNKNOWN - PENDING') contact_name,email,h attr_hash,iff(old_key is null,'1900-01-01'::timestamp_ntz,eff) valid_from,'9999-12-31'::timestamp_ntz valid_to,true is_current,h is null is_inferred from e where old_key is null or (not old_inferred and h is distinct from old_hash and eff>old_from)),
closed as (select c.contact_key,c.contact_id,c.contact_name,c.email,c.attr_hash,c.valid_from,e.eff valid_to,false is_current,c.is_inferred from cur c join e on e.old_key=c.contact_key where not e.old_inferred and e.h is distinct from e.old_hash and e.eff>e.old_from),
completed as (select old_key contact_key,contact_id,contact_name,email,h,old_from,'9999-12-31'::timestamp_ntz,true,false from e where old_key is not null and h is not null and h is distinct from old_hash and (old_inferred or eff<=old_from))
select * from new_versions union all select * from closed union all select * from completed
{% if not is_incremental() %} union all select -1,'UNKNOWN','UNKNOWN',null,null,'1900-01-01'::timestamp_ntz,'9999-12-31'::timestamp_ntz,true,false {% endif %}
