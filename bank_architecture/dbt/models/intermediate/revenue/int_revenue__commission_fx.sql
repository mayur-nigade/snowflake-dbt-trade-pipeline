with m as (select * from {{ ref('int_revenue__commission_matched') }})
select m.*, f.rate_to_usd fx_rate from m left join {{ ref('int_finance__fx_daily') }} f on f.ccy=m.ccy and f.calendar_date=m.trade_date
