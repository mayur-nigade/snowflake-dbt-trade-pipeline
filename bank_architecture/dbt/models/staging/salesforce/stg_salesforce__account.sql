select account_id, name, segment__c, tier__c, billing_country, owner_id, is_deleted, last_modified_date, event_date, commit_ts, change_seq, dw_merged_at, dw_run_id, last_modified_date AS last_modified_ts
from {{ source('silver_crm', 'account') }}
