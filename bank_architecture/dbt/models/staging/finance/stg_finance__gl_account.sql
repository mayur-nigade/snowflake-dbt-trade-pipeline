select gl_account_code, mapping_group, name, event_date, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_finance', 'gl_account') }}
