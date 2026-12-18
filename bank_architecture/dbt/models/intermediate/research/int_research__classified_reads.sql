-- int_research__classified_reads: scanner and internal reads flagged, never removed
with h as (select * from {{ ref('int_research__reads_in_scope') }}),
ua as (
  select distinct h.hit_id from h
  join {{ ref('seed_scanner_networks') }} s
    on s.pattern_type = 'USER_AGENT' and h.user_agent ilike s.pattern and h.read_date >= s.valid_from),
ip as (
  select distinct h.hit_id from h
  join {{ ref('seed_scanner_networks') }} s
    on s.pattern_type = 'IP_RANGE' and h.read_date >= s.valid_from
   and parse_ip(h.client_ip, 'INET', 1):ipv4::number
       between parse_ip(s.pattern, 'INET'):ipv4_range_start::number and parse_ip(s.pattern, 'INET'):ipv4_range_end::number)
select h.*,
  (ua.hit_id is not null
   or ip.hit_id is not null
   or datediff(second, h.email_sent_ts_utc, h.read_ts_utc) between 0 and {{ var('scanner_open_seconds') }}
   or count(*) over (partition by h.contact_id, date_trunc(second, h.read_ts_utc)) >= 3) as is_scanner,
  (h.contact_domain = 'bank.example') as is_internal
from h
left join ua on ua.hit_id = h.hit_id
left join ip on ip.hit_id = h.hit_id
