select coverage_id, analyst_id, analyst_name, report_id, event_date, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_readership', 'analyst_coverage') }}
