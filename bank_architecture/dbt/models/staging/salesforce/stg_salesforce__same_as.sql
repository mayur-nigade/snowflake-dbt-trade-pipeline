select source_client_id, master_client_id, match_method, confidence, approved_by, approved_at, event_date, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_crm', 'same_as') }}
