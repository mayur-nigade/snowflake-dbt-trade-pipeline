select legal_entity_code, parent_code, name, lei, event_date, commit_ts, change_seq, dw_merged_at, dw_run_id
from {{ source('silver_finance', 'legal_entity_hier') }}
