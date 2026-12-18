-- int_client__xref (persisted incremental, tag conformed_keys): source account → golden client
{{ config(materialized='incremental', incremental_strategy='merge', unique_key='source_client_id',
          transient=false, access='protected', tags=['conformed_keys', 'daily'], on_schema_change='fail',
          pre_hook=["{{ capture_checkpoint('MERGE') }}"]) }}
with incoming as (            -- every source account referenced by a fact source in the window
  select 'TRD:' || client_id as source_client_id from {{ ref('stg_trades__trade_event') }}
   where {{ incremental_window() }} and nullif(trim(client_id), '') is not null
  union
  select 'TRD:' || client_id from {{ ref('stg_trades__allocation') }}
   where {{ incremental_window() }} and nullif(trim(client_id), '') is not null
  union
  select 'BIL:' || client_account_id from {{ ref('stg_revenue__commission') }}
   where {{ incremental_window() }} and nullif(trim(client_account_id), '') is not null
  union
  select 'SF:' || c.account_id from {{ ref('stg_readership__read_hit') }} h
  join {{ ref('stg_salesforce__contact') }} c on c.contact_id = h.contact_id
   where {{ incremental_window('h.dw_merged_at') }}
),
sal as (                      -- latest approved same-as decision per source key (vault)
  select source_client_id, master_client_id, match_method, approved_at, load_ts
  from {{ ref('sal_client') }}
  qualify row_number() over (partition by source_client_id order by approved_at desc) = 1),
keys as (
  select source_client_id from incoming
  union select source_client_id from {{ ref('hub_client') }}
  union select 'TRD:'||client_account_id from {{ source('silver_trades','trade_event_cold') }} where nullif(trim(client_account_id),'') is not null
  union
  select source_client_id from sal where {{ incremental_window('load_ts') }}
)
select k.source_client_id,
       coalesce(s.master_client_id, {% if is_incremental() %}x.golden_client_id, {% endif %}k.source_client_id) as golden_client_id,
       coalesce(s.match_method, {% if is_incremental() %}x.match_method, {% endif %}'PROVISIONAL')          as match_method,
       {% if is_incremental() %}coalesce(x.first_seen_at, current_timestamp()){% else %}current_timestamp(){% endif %}::timestamp_ntz as first_seen_at,
       current_timestamp()::timestamp_ntz as updated_at
from keys k
left join sal s using (source_client_id)
{% if is_incremental() %}left join {{ this }} x using (source_client_id){% endif %}
