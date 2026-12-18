select booking_id, trade_id, trade_date, client_account_id, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_trades', 'booking_hot') }}
