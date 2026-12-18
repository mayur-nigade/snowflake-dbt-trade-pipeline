{{ config(schema='FINANCE',alias='SV_FINANCE_GL',meta={'read_role':'FINANCE_READ'}) }}
select business_date,legal_entity_key,gl_account_key,amount_usd from {{ pub('fct_gl_revenue') }}
