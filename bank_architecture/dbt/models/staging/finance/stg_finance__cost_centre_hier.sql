select cost_centre_code, parent_code, name, owner, event_date, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_finance', 'cost_centre_hier') }}
