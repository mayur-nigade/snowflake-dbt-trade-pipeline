select override_id, golden_client_id, attribute, override_value, status, approved_at, event_date, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_finance', 'client_override') }}
