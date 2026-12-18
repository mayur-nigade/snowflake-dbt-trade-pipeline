select instrument_id, instrument_name, instrument_class, event_date, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_trades', 'instrument') }}
