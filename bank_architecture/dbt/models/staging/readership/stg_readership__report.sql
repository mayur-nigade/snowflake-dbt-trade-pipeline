select report_id, report_name, analyst_id, event_date, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_readership', 'report') }}
