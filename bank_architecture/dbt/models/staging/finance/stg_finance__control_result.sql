select control_id, business_date, entity, row_count, amount_total, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_finance', 'control_result') }}
