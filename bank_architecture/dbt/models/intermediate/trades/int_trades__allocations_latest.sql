{{ config(access='protected') }}
select * from {{ ref('stg_trades__allocation') }} qualify row_number() over(partition by allocation_id order by commit_ts desc,change_seq desc)=1
