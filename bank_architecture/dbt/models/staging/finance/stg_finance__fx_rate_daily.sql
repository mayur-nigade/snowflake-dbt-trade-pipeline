select ccy, rate_date, rate_to_usd, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_finance', 'fx_rate_daily') }}
