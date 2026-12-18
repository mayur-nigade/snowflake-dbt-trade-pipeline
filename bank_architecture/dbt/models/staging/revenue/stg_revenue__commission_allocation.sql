select allocation_id, fee_type_code, trade_date, amount_local, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_revenue', 'commission_allocation_hot') }}
