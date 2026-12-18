{{ config(tags=['conformed_keys']) }}
select to_number(to_char(calendar_date,'YYYYMMDD')) date_key,calendar_date,fiscal_year,fiscal_quarter,fiscal_period from {{ ref('seed_fiscal_calendar') }}
