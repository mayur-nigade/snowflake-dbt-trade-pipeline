select contact_id, account_id, name, email, last_modified_ts, is_deleted, event_date, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_crm', 'contact') }}
