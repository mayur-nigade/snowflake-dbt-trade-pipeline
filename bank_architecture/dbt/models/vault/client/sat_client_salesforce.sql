-- models/vault/client/sat_client_salesforce.sql
{{ config(alias='SAT_CLIENT_SALESFORCE',
          pre_hook="{{ capture_checkpoint('RAW', 'select max(load_ts) from RAW.CRM.ACCOUNT') }}") }}
with src as (                          -- one row per account per source change time (exact replays collapse)
  select {{ hash_key(["'SF:' || account_id"]) }} as hk_client,
         {{ hash_diff(['account_name', 'segment', 'tier', 'billing_country', 'owner_id', 'is_deleted']) }} as hash_diff,
         account_name, segment, tier, billing_country, owner_id, is_deleted,
         last_modified_ts as effective_ts
  from {{ ref('stg_salesforce__account_history') }}
  where {{ incremental_window('load_ts', 'RAW') }}
  qualify row_number() over (partition by account_id, last_modified_ts order by load_ts desc, src_file desc, src_row desc) = 1
),
seq as (                               -- batch rows plus the existing rows of the same keys, in time order
  select hk_client, hash_diff, effective_ts, 'B' as origin from src
  {% if is_incremental() %}
  union all
  select hk_client, hash_diff, effective_ts, 'T' from {{ this }}
  where hk_client in (select hk_client from src)
  {% endif %}
),
chg as (
  select hk_client, effective_ts, origin,
         hash_diff is distinct from lag(hash_diff) over (partition by hk_client
                                                         order by effective_ts, iff(origin = 'T', 0, 1)) as is_change
  from seq
)
select s.hk_client, s.hash_diff, s.account_name, s.segment, s.tier, s.billing_country, s.owner_id, s.is_deleted,
       s.effective_ts, current_timestamp()::timestamp_ntz as load_ts, 'SALESFORCE' as record_source
from src s
join chg c on c.hk_client = s.hk_client and c.effective_ts = s.effective_ts and c.origin = 'B' and c.is_change
