select account_id, billing_entity, event_date, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_revenue', 'client_account') }}
