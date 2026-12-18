{{ config(alias='SAL_CLIENT') }}
select source_client_id,master_client_id,match_method,confidence,approved_by,approved_at,dw_merged_at load_ts
from {{ source('silver_crm','same_as') }} s
{% if is_incremental() %} where not exists(select 1 from {{ this }} t where t.source_client_id=s.source_client_id and t.approved_at=s.approved_at){% endif %}
