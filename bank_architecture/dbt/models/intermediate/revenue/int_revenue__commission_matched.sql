-- int_revenue__commission_matched: each commission to its allocation; unmatched kept and flagged
select c.commission_id, c.fee_type_code, a.trade_id, a.allocation_id, a.client_id, a.desk_id, a.trade_date,
       c.amount_local, c.ccy, c.gl_account_code, c.cost_centre_code, c.legal_entity_code,
       (a.allocation_id is null) as is_unmatched, c.commit_ts, c.change_seq,
       c.dw_merged_at as commission_merged_at, a.dw_merged_at as allocation_merged_at
from {{ ref('stg_revenue__commission') }} c
left join {{ ref('int_trades__allocations_latest') }} a on a.allocation_id = c.allocation_id
