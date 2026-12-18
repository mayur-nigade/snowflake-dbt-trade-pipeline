select invoice_id, client_account_id, business_date, amount_local, ccy, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_revenue', 'invoice_hot') }}
