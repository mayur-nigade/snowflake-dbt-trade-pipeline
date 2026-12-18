select allocation_id, trade_id, client_account_id, desk_code, legal_entity_code, trade_date, qty, notional, commit_ts, change_seq, dw_merged_at, dw_run_id, client_account_id AS client_id, desk_code AS desk_id
from {{ source('silver_trades', 'allocation_hot') }}
