-- models/marts/dynamic/dct_readership_summary.sql
{{ config(alias='DCT_READERSHIP_SUMMARY',materialized='dynamic_table', snowflake_warehouse='WH_READERSHIP', schema='RESEARCH',
          target_lag='1 day', refresh_mode='INCREMENTAL', on_configuration_change='apply',
          meta={'read_role': 'RESEARCH_READ'}) }}
select read_date, client_key, report_id, channel,
       count(*) as hits, count_if(is_billable) as billable_hits
from {{ pub('fct_research_readership') }}
group by 1, 2, 3, 4
