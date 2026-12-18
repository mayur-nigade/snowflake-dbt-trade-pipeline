-- models/marts/research/fct_research_readership.sql
{{ config(materialized='incremental', alias='FCT_RESEARCH_READERSHIP',
    incremental_strategy=('microbatch' if var('backfill_mode', false) else 'delete+insert'),
    unique_key='read_date', event_time='read_ts_utc', batch_size='day', begin='2016-01-01',
    cluster_by=['read_date', 'client_key'], full_refresh=false, meta={'read_role': 'RESEARCH_READ'},
    pre_hook=["{{ capture_checkpoint('MERGE') }}"],
    post_hook=["{{ delete_cdc_keys(['hit_id'], source('silver_readership', 'read_hit_deleted')) }}",
               "{{ delete_relocated_rows('hit_id', 'read_date', 'READ_HIT') }}"]) }}
with c as (select * from {{ ref('int_research__classified_reads') }} where not is_scanner),
b as (select hit_id, is_billable from {{ ref('int_research__billable_reads') }}),
ct as (select contact_id, account_id from {{ ref('stg_salesforce__contact') }}),
x as (select source_client_id, golden_client_id from {{ ref('int_client__xref') }})
select c.hit_id, c.read_date, c.read_ts_utc, c.report_id, c.contact_id, c.channel,
       case when ct.account_id is null then -1 else dc.client_key end as client_key,
       c.is_internal, b.is_billable, c.commit_ts, c.change_seq, c.dw_merged_at as src_merged_at,
       {{ audit_columns() }}
from c
join b using (hit_id)
left join ct using (contact_id)
left join x on x.source_client_id = 'SF:' || ct.account_id
{{ pit_join(ref('dim_client'), 'dc', 'x.golden_client_id', 'golden_client_id', 'c.read_ts_utc') }}
