-- tests/singular/revenue_ties_to_gl.sql
{{ config(severity=var('recon_severity'), store_failures=true) }}
with src as (
  select legal_entity_key, gl_account_key, fiscal_period, sum(commission_usd) amt
  from {{ ref('fct_commission_revenue') }} group by 1, 2, 3),
gl as (
  select legal_entity_key, gl_account_key, fiscal_period, sum(amount_usd) amt
  from {{ ref('fct_gl_revenue') }} group by 1, 2, 3)
select coalesce(s.legal_entity_key, g.legal_entity_key) legal_entity_key, s.amt src_amt, g.amt gl_amt
from src s full join gl g using (legal_entity_key, gl_account_key, fiscal_period)
where abs(coalesce(s.amt, 0) - coalesce(g.amt, 0)) > 1.00      -- tolerance USD 1.00
