{{ config(materialized='view',alias='FCT_COMMISSION_REVENUE_V1',meta={'publish':false},contract={'enforced':false}) }}
select commission_id,sum(commission_usd) commission_usd from {{ ref('fct_commission_revenue',v=2) }} group by 1
