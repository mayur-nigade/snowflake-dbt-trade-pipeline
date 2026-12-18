-- models/marts/dynamic/dct_client_pack_revenue.sql
{{ config(materialized='dynamic_table', snowflake_warehouse='WH_REVENUE', schema='REVENUE',
          target_lag='1 hour', refresh_mode='INCREMENTAL', on_configuration_change='apply',
          meta={'read_role': 'REVENUE_READ'}) }}
with c as (select client_key,fiscal_period,sum(commission_usd) commission_usd from {{ pub('agg_revenue_client_daily') }} group by 1,2),
b as (select client_key,fiscal_period,sum(billed_usd) research_billed_usd from {{ pub('agg_invoice_client_cycle') }} group by 1,2)
select coalesce(c.client_key,b.client_key) client_key,coalesce(c.fiscal_period,b.fiscal_period) fiscal_period,c.commission_usd,b.research_billed_usd from c full join b using(client_key,fiscal_period)
