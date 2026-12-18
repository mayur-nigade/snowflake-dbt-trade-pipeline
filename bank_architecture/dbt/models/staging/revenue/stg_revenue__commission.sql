select commission_id, fee_type_code, allocation_id, client_account_id, trade_date, amount_local, ccy, gl_account_code, cost_centre_code, legal_entity_code, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_revenue', 'commission_hot') }}
