{{ config(schema='RESEARCH',alias='SV_RESEARCH_READERSHIP',meta={'read_role':'RESEARCH_READ'}) }}
select read_date,report_id,channel,hits,billable_hits from {{ pub('agg_readership_report_daily') }}
