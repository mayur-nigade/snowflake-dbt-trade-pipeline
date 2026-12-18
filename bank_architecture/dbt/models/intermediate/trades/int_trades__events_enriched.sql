{{ config(access='protected') }}
select * from {{ ref('stg_trades__trade_event') }}
