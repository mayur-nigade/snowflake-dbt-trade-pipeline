{{ config(alias='SAT_CLIENT_BILLING',pre_hook="{{ capture_checkpoint('RAW','select max(load_ts) from RAW.REVENUE.CLIENT_ACCOUNT') }}") }}
with s as (select {{ hash_key(["'BIL:' || account_id"]) }} hk_client, {{ hash_diff(['billing_entity']) }} hash_diff,
billing_entity, commit_ts effective_ts, load_ts, src_file,src_row from {{ source('raw_revenue','client_account') }} where op <> 'D'
qualify row_number() over(partition by account_id,commit_ts order by change_seq desc,load_ts desc,src_file desc,src_row desc)=1)
select hk_client,hash_diff,billing_entity,effective_ts,load_ts from s
{% if is_incremental() %} where not exists(select 1 from {{ this }} t where t.hk_client=s.hk_client and t.effective_ts=s.effective_ts and t.hash_diff=s.hash_diff){% endif %}
