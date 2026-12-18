select coverage_id, account_id, owner_id, last_modified_ts, is_deleted, event_date, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_crm', 'coverage') }}
