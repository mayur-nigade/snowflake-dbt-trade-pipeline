{{ config(alias='SAT_CLIENT_STATUS') }}
with s as (
select {{ hash_key(["'SF:'||account_id"]) }} hk_client,coalesce(is_deleted,false) is_deleted,last_modified_date effective_ts,load_ts from {{ source('raw_crm','account') }}
union all select {{ hash_key(["'TRD:'||account_id"]) }},op='D',commit_ts,load_ts from {{ source('raw_trades','client_account') }}
union all select {{ hash_key(["'BIL:'||account_id"]) }},op='D',commit_ts,load_ts from {{ source('raw_revenue','client_account') }})
select hk_client,is_deleted,effective_ts,load_ts from s
{% if is_incremental() %} where not exists(select 1 from {{ this }} t where t.hk_client=s.hk_client and t.effective_ts=s.effective_ts and t.is_deleted=s.is_deleted){% endif %}
qualify row_number() over(partition by hk_client,effective_ts order by load_ts desc)=1
