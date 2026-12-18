select billing_plan_id, price, count_rule, status, event_date, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_revenue', 'billing_plan') }}
