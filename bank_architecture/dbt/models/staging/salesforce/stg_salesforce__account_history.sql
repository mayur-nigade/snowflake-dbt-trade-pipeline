-- models/staging/salesforce/stg_salesforce__account_history.sql   (RAW, every extracted version)
select account_id::varchar as account_id, name as account_name, segment__c as segment, tier__c as tier,
       billing_country, owner_id, coalesce(is_deleted, false) as is_deleted,
       last_modified_date::timestamp_ntz as last_modified_ts, load_ts, src_file, src_row
from {{ source('raw_crm', 'account') }}
