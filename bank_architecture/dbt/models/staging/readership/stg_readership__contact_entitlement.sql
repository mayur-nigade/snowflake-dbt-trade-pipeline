select entitlement_id, contact_id, plan_active, valid_from, valid_to, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_readership', 'contact_entitlement') }}
