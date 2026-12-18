{{ config(materialized='incremental',unique_key='invoice_line_id',incremental_strategy='merge',pre_hook="{{ capture_checkpoint() }}",post_hook="{{ delete_cdc_keys(['invoice_line_id'],source('silver_revenue','invoice_line_deleted')) }}") }}
select i.invoice_line_id,i.invoice_id,i.billing_plan_id,i.cycle_id,i.business_date,to_char(i.business_date,'YYYY-MM') fiscal_period,
coalesce(c.client_key,-1) client_key,i.billed_usd,try_parse_json(i.billed_hit_ids) billed_hit_ids,i.commit_ts,i.change_seq,i.dw_merged_at src_merged_at,{{ audit_columns() }}
from {{ ref('stg_revenue__invoice_line') }} i left join {{ ref('int_client__xref') }} x on x.source_client_id='BIL:'||i.client_account_id
{{ pit_join(ref('dim_client'),'c','x.golden_client_id','golden_client_id','i.business_date') }}
where {{ incremental_window('i.dw_merged_at') }}
