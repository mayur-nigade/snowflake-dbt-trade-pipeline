{{ config(materialized='incremental',incremental_strategy='merge',unique_key='instrument_key',tmp_relation_type='table',full_refresh=false,tags=['conformed_keys']) }}
with a as (select instrument_id,instrument_name as instrument_name,instrument_class,dbt_valid_from::timestamp_ntz eff,
{{ hash_diff(['instrument_name','instrument_class']) }} h from {{ ref('snp_instrument') }}
qualify row_number() over(partition by instrument_id order by dbt_valid_from desc)=1),
seen as (select instrument_id from {{ source('silver_trades','trade_event_hot') }} union select instrument_id from {{ source('silver_trades','trade_event_cold') }} union select instrument_id from a),
cur as (
{% if is_incremental() %} select * from {{ this }} where is_current and instrument_key<>-1
{% else %} select null::number instrument_key,null::varchar instrument_id,null::varchar instrument_name,null::varchar instrument_class,null::varchar attr_hash,null::timestamp_ntz valid_from,null::timestamp_ntz valid_to,false is_current,false is_inferred where false {% endif %}),
e as (select s.instrument_id,a.instrument_name,a.instrument_class,a.h,a.eff,c.instrument_key old_key,c.valid_from old_from,c.is_inferred old_inferred,c.attr_hash old_hash from seen s left join a using(instrument_id) left join cur c using(instrument_id) where nullif(trim(s.instrument_id),'') is not null),
new_versions as (select {{ key_seq('instrument') }}.nextval instrument_key,instrument_id,coalesce(instrument_name,'UNKNOWN - PENDING') instrument_name,instrument_class,h attr_hash,iff(old_key is null,'1900-01-01'::timestamp_ntz,eff) valid_from,'9999-12-31'::timestamp_ntz valid_to,true is_current,h is null is_inferred from e where old_key is null or (not old_inferred and h is distinct from old_hash and eff>old_from)),
closed as (select c.instrument_key,c.instrument_id,c.instrument_name,c.instrument_class,c.attr_hash,c.valid_from,e.eff valid_to,false is_current,c.is_inferred from cur c join e on e.old_key=c.instrument_key where not e.old_inferred and e.h is distinct from e.old_hash and e.eff>e.old_from),
completed as (select old_key instrument_key,instrument_id,instrument_name,instrument_class,h,old_from,'9999-12-31'::timestamp_ntz,true,false from e where old_key is not null and h is not null and h is distinct from old_hash and (old_inferred or eff<=old_from))
select * from new_versions union all select * from closed union all select * from completed
{% if not is_incremental() %} union all select -1,'UNKNOWN','UNKNOWN',null,null,'1900-01-01'::timestamp_ntz,'9999-12-31'::timestamp_ntz,true,false {% endif %}
