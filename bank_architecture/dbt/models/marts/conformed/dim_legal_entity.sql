{{ config(materialized='incremental',incremental_strategy='merge',unique_key='legal_entity_key',tmp_relation_type='table',full_refresh=false,tags=['conformed_keys']) }}
with a as (select legal_entity_code,name as legal_entity_name,lei,dbt_valid_from::timestamp_ntz eff,
{{ hash_diff(['name','lei']) }} h from {{ ref('snp_legal_entity') }}
qualify row_number() over(partition by legal_entity_code order by dbt_valid_from desc)=1),
seen as (select legal_entity_code from {{ source('silver_trades','trade_event_hot') }} union select legal_entity_code from {{ source('silver_trades','trade_event_cold') }} union select legal_entity_code from {{ source('silver_revenue','commission_hot') }} union select legal_entity_code from {{ source('silver_finance','gl_revenue') }} union select legal_entity_code from a),
cur as (
{% if is_incremental() %} select * from {{ this }} where is_current and legal_entity_key<>-1
{% else %} select null::number legal_entity_key,null::varchar legal_entity_code,null::varchar legal_entity_name,null::varchar lei,null::varchar attr_hash,null::timestamp_ntz valid_from,null::timestamp_ntz valid_to,false is_current,false is_inferred where false {% endif %}),
e as (select s.legal_entity_code,a.legal_entity_name,a.lei,a.h,a.eff,c.legal_entity_key old_key,c.valid_from old_from,c.is_inferred old_inferred,c.attr_hash old_hash from seen s left join a using(legal_entity_code) left join cur c using(legal_entity_code) where nullif(trim(s.legal_entity_code),'') is not null),
new_versions as (select {{ key_seq('legal_entity') }}.nextval legal_entity_key,legal_entity_code,coalesce(legal_entity_name,'UNKNOWN - PENDING') legal_entity_name,lei,h attr_hash,iff(old_key is null,'1900-01-01'::timestamp_ntz,eff) valid_from,'9999-12-31'::timestamp_ntz valid_to,true is_current,h is null is_inferred from e where old_key is null or (not old_inferred and h is distinct from old_hash and eff>old_from)),
closed as (select c.legal_entity_key,c.legal_entity_code,c.legal_entity_name,c.lei,c.attr_hash,c.valid_from,e.eff valid_to,false is_current,c.is_inferred from cur c join e on e.old_key=c.legal_entity_key where not e.old_inferred and e.h is distinct from e.old_hash and e.eff>e.old_from),
completed as (select old_key legal_entity_key,legal_entity_code,legal_entity_name,lei,h,old_from,'9999-12-31'::timestamp_ntz,true,false from e where old_key is not null and h is not null and h is distinct from old_hash and (old_inferred or eff<=old_from))
select * from new_versions union all select * from closed union all select * from completed
{% if not is_incremental() %} union all select -1,'UNKNOWN','UNKNOWN',null,null,'1900-01-01'::timestamp_ntz,'9999-12-31'::timestamp_ntz,true,false {% endif %}
