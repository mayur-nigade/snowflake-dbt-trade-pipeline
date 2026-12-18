-- int_research__billable_reads: one billable read per contact per report per billing day, counted among eligible reads only
with r as (select * from {{ ref('int_research__classified_reads') }}),
ent as (
  select r.hit_id, e.plan_active
  from r
  join {{ ref('int_research__entitled_contacts') }} e
    on e.contact_id = r.contact_id and r.read_date >= e.valid_from and r.read_date < e.valid_to   -- half-open
  qualify row_number() over (partition by r.hit_id order by e.valid_from desc) = 1),
flag as (
  select r.*, (coalesce(ent.plan_active, false) and not r.is_scanner and not r.is_internal) as is_eligible
  from r left join ent on ent.hit_id = r.hit_id)
select hit_id,
       is_eligible
       and row_number() over (partition by contact_id, report_id, read_date, is_eligible
                              order by read_ts_utc, hit_id) = 1 as is_billable
from flag
