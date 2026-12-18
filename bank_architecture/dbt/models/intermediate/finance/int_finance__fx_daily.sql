-- int_finance__fx_daily: one rate per currency per calendar day; as-of lookup with a staleness limit; USD = 1
{{ config(access='protected') }}
with cal  as (select calendar_date from {{ ref('seed_fiscal_calendar') }} where calendar_date <= current_date),
ccy  as (select distinct ccy from {{ ref('stg_finance__fx_rate_daily') }} where ccy <> 'USD'),
grid as (select c.calendar_date, x.ccy from cal c cross join ccy x),
asof as (
  select g.calendar_date, g.ccy, r.rate_to_usd, r.rate_date
  from grid g
  asof join {{ ref('stg_finance__fx_rate_daily') }} r
    match_condition (g.calendar_date >= r.rate_date)
    on g.ccy = r.ccy
)
select calendar_date, ccy,
       iff(datediff(day, rate_date, calendar_date) <= {{ var('fx_max_stale_days') }}, rate_to_usd, null) as rate_to_usd,
       rate_date
from asof
union all
select calendar_date, 'USD', 1::number(38,10), calendar_date from cal
