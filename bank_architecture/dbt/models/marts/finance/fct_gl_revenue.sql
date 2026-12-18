-- models/marts/finance/fct_gl_revenue.sql
{{ config(materialized='incremental', incremental_strategy='delete+insert', unique_key='business_date',
          alias='FCT_GL_REVENUE', full_refresh=false, meta={'read_role': 'FINANCE_READ'},
          pre_hook=["{{ capture_checkpoint('MERGE') }}"]) }}
with g as (select * from {{ ref('stg_finance__gl_revenue') }}),
affected as (select distinct business_date from g where {{ incremental_window('dw_merged_at') }})
select g.gl_line_id, g.business_date, d.fiscal_period, le.legal_entity_key, gl.gl_account_key, cc.cost_centre_key,
       g.ccy, g.amount_local, round(g.amount_local * fx.rate_to_usd, 2) as amount_usd,
       g.dw_merged_at as src_merged_at, {{ audit_columns() }}
from g
join affected a using (business_date)
join {{ ref('dim_date') }} d on d.calendar_date = g.business_date
{{ pit_join(ref('dim_legal_entity'), 'le', 'g.legal_entity_code', 'legal_entity_code', 'g.business_date') }}
{{ pit_join(ref('dim_gl_account'), 'gl', 'g.gl_account_code', 'gl_account_code', 'g.business_date') }}
{{ pit_join(ref('dim_cost_centre'), 'cc', 'g.cost_centre_code', 'cost_centre_code', 'g.business_date') }}
left join {{ ref('int_finance__fx_daily') }} fx on fx.ccy = g.ccy and fx.calendar_date = g.business_date
