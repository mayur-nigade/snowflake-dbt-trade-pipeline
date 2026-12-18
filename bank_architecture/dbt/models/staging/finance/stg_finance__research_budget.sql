select budget_id, golden_client_id, business_date, budget_usd, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_finance', 'research_budget') }}
