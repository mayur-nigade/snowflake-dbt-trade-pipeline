{{ config(alias='SAT_CLIENT_TRADING',pre_hook="{{ capture_checkpoint('RAW','select max(load_ts) from RAW.TRADES.CLIENT_ACCOUNT') }}") }}
with s as (select {{ hash_key(["'TRD:' || account_id"]) }} hk_client, {{ hash_diff(['lei']) }} hash_diff,
lei, commit_ts effective_ts, load_ts, src_file,src_row from {{ source('raw_trades','client_account') }} where op <> 'D'
qualify row_number() over(partition by account_id,commit_ts order by change_seq desc,load_ts desc,src_file desc,src_row desc)=1)
select hk_client,hash_diff,lei,effective_ts,load_ts from s
{% if is_incremental() %} where not exists(select 1 from {{ this }} t where t.hk_client=s.hk_client and t.effective_ts=s.effective_ts and t.hash_diff=s.hash_diff){% endif %}
