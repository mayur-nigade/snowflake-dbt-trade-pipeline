-- int_client__survivorship: one winning value per attribute per golden client
with x as (
  select golden_client_id, source_client_id, {{ hash_key(['source_client_id']) }} as hk_client
  from {{ ref('int_client__xref') }}),
sf as (select hk_client, account_name, segment, tier, effective_ts from {{ ref('sat_client_salesforce') }}
       qualify row_number() over (partition by hk_client order by effective_ts desc, load_ts desc) = 1),
bl as (select hk_client, billing_entity, effective_ts from {{ ref('sat_client_billing') }}
       qualify row_number() over (partition by hk_client order by effective_ts desc, load_ts desc) = 1),
tr as (select hk_client, lei, effective_ts from {{ ref('sat_client_trading') }}
       qualify row_number() over (partition by hk_client order by effective_ts desc, load_ts desc) = 1),
st as (select hk_client, is_deleted, effective_ts from {{ ref('sat_client_status') }}
       qualify row_number() over (partition by hk_client order by effective_ts desc, load_ts desc) = 1),
ov as (select golden_client_id, max_by(override_value, approved_at) as tier_override, max(approved_at) as ov_ts
       from {{ ref('stg_finance__client_override') }}
       where attribute = 'tier' and status = 'APPROVED' group by 1)
select x.golden_client_id,
  max_by(sf.account_name, sf.effective_ts)   as client_legal_name,   -- Salesforce wins
  max_by(sf.segment, sf.effective_ts)        as segment,
  max_by(bl.billing_entity, bl.effective_ts) as billing_entity,      -- Billing wins
  max_by(tr.lei, tr.effective_ts)            as lei,                 -- Trading wins
  coalesce(max(ov.tier_override), max_by(sf.tier, sf.effective_ts)) as tier,   -- approved override first
  coalesce(booland_agg(st.is_deleted), false) as is_deleted,                    -- deleted only when every source is deleted
  greatest(coalesce(max(sf.effective_ts), '1900-01-01'), coalesce(max(bl.effective_ts), '1900-01-01'),
           coalesce(max(tr.effective_ts), '1900-01-01'), coalesce(max(st.effective_ts), '1900-01-01'),
           coalesce(max(ov.ov_ts), '1900-01-01'))::timestamp_ntz as attr_effective_ts
from x
left join sf using (hk_client)
left join bl using (hk_client)
left join tr using (hk_client)
left join st using (hk_client)
left join ov on ov.golden_client_id = x.golden_client_id
group by x.golden_client_id
having count(sf.hk_client) + count(bl.hk_client) + count(tr.hk_client) > 0      -- only golden ids with real attributes
