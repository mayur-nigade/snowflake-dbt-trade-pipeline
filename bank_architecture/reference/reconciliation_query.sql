with dates as (
  select current_date - 1 as business_date
  union select new_event_date from OPS.MONITOR.LATE_CORRECTION_LOG where dw_merged_at > :last_recon_at and new_event_date is not null
  union select old_event_date from OPS.MONITOR.LATE_CORRECTION_LOG where dw_merged_at > :last_recon_at and old_event_date is not null
  union select event_date     from SILVER.TRADES.TRADE_EVENT_DELETED  where dw_merged_at > :last_recon_at
),
src as (select * from OPS.RECON.SOURCE_CONTROL_TOTALS where business_date in (select business_date from dates)),
tgt as (select * from OPS.RECON.V_SILVER_TOTALS      where business_date in (select business_date from dates)),
caught_up as (   -- has SILVER merged everything the source had committed when the control file was written?
  select entity, max(started_at) as last_merge_start
  from OPS.MONITOR.MERGE_RUN_LOG where status = 'SUCCESS' group by entity)
select coalesce(s.entity, t.entity) as entity, coalesce(s.business_date, t.business_date) as business_date,
       s.row_count as src_rows, t.row_count as tgt_rows, s.amount_total as src_amt, t.amount_total as tgt_amt,
       case
         when s.entity is not null
              and cu.last_merge_start < dateadd(minute, c.cdc_batch_minutes + 5, s.extracted_at) then 'PENDING'
         when coalesce(s.row_count, 0) = coalesce(t.row_count, 0)
              and abs(coalesce(s.amount_total, 0) - coalesce(t.amount_total, 0)) <= 0.01 then 'PASS'
         else 'FAIL' end as status
from src s
full join tgt t using (entity, business_date)
left join caught_up cu on cu.entity = coalesce(s.entity, t.entity)
left join OPS.CONTROL.CDC_TABLE_CONFIG c on c.entity = coalesce(s.entity, t.entity)
