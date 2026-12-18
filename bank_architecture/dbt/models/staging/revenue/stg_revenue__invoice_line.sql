select invoice_line_id, invoice_id, client_account_id, billing_plan_id, cycle_id, business_date, billed_usd, billed_hit_ids, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_revenue', 'invoice_line_hot') }}
