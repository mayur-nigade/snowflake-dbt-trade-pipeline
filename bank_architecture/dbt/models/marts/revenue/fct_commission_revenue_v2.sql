-- models/marts/revenue/fct_commission_revenue_v2.sql
{{ config(
    materialized='incremental', incremental_strategy='merge_dynamic_window', unique_key='commission_key',
    window_column='trade_date', window_log_entity='COMMISSION', window_log_key='commission_id',
    orphan_parent_key='commission_id', tmp_relation_type='table',
    alias='FCT_COMMISSION_REVENUE', cluster_by=['trade_date', 'legal_entity_key'], full_refresh=false,
    meta={'read_role': 'FINANCE_READ'}, tags=['hourly_trades', 'month_end'],
    pre_hook=["{{ capture_checkpoint('MERGE') }}"],
    post_hook=["{{ delete_cdc_keys(['commission_id'], source('silver_revenue', 'commission_deleted')) }}"]
) }}
with m as (
    select * from {{ ref('int_revenue__commission_fx') }}
    {% if is_incremental() %}
    where commission_merged_at > {{ ckpt_lower_bound('MERGE') }}
       or allocation_merged_at > {{ ckpt_lower_bound('MERGE') }}
    {% endif %}
),
x as (select source_client_id, golden_client_id from {{ ref('int_client__xref') }})
select
    {{ dbt_utils.generate_surrogate_key(['m.commission_id', 'm.fee_type_code']) }} as commission_key,
    m.commission_id, m.fee_type_code, m.allocation_id, m.trade_id, m.trade_date, m.desk_id,
    case when nullif(trim(m.client_id), '') is null then -1 else c.client_key end as client_key,
    le.legal_entity_key, cc.cost_centre_key, gl.gl_account_key,
    m.amount_local, m.ccy, m.fx_rate, round(m.amount_local * m.fx_rate, 2) as commission_usd,
    to_char(m.trade_date,'YYYY-MM') fiscal_period, m.is_unmatched, m.commit_ts, m.change_seq, m.commission_merged_at as src_merged_at,
    {{ audit_columns() }}
from m
left join x on x.source_client_id = 'TRD:' || m.client_id
{{ pit_join(ref('dim_client'), 'c', 'x.golden_client_id', 'golden_client_id', 'm.trade_date') }}
{{ pit_join(ref('dim_legal_entity'), 'le', 'm.legal_entity_code', 'legal_entity_code', 'm.trade_date') }}
{{ pit_join(ref('dim_cost_centre'), 'cc', 'm.cost_centre_code', 'cost_centre_code', 'm.trade_date') }}
{{ pit_join(ref('dim_gl_account'), 'gl', 'm.gl_account_code', 'gl_account_code', 'm.trade_date') }}
