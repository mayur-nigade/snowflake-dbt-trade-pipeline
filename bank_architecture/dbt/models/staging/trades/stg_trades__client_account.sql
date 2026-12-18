select account_id, lei, event_date, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_trades', 'client_account') }}
