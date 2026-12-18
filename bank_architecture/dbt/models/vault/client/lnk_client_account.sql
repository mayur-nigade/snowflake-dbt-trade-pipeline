{{ config(alias='LNK_CLIENT_ACCOUNT') }}
select {{ hash_key(['source_client_id','master_client_id']) }} hk_link,{{ hash_key(['source_client_id']) }} hk_client,{{ hash_key(['master_client_id']) }} hk_master,source_client_id,master_client_id,approved_at load_ts
from {{ ref('sal_client') }} s
{% if is_incremental() %} where not exists(select 1 from {{ this }} t where t.hk_link={{ hash_key(['s.source_client_id','s.master_client_id']) }}){% endif %}
qualify row_number() over(partition by source_client_id,master_client_id order by approved_at)=1
