select gl_line_id, business_date, legal_entity_code, gl_account_code, cost_centre_code, ccy, amount_local, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_finance', 'gl_revenue') }}
