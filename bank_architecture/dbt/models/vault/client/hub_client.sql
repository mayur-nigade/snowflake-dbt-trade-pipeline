{{ config(alias='HUB_CLIENT') }}
with k as (
select 'SF:'||account_id source_client_id,load_ts from {{ source('raw_crm','account') }}
union all select 'TRD:'||account_id,load_ts from {{ source('raw_trades','client_account') }}
union all select 'BIL:'||account_id,load_ts from {{ source('raw_revenue','client_account') }})
select {{ hash_key(['source_client_id']) }} hk_client,source_client_id,min(load_ts) load_ts from k
{% if is_incremental() %} where not exists(select 1 from {{ this }} t where t.source_client_id=k.source_client_id){% endif %}
group by 1,2
