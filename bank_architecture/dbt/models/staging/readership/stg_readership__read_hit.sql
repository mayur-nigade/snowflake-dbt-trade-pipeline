-- models/staging/readership/stg_readership__read_hit.sql   (config event_time: read_ts_utc, 2.6)
select hit_id::varchar as hit_id, contact_id::varchar as contact_id, report_id::varchar as report_id,
       upper(channel) as channel, user_agent, client_ip, lower(split_part(contact_email, '@', 2)) as contact_domain,
       read_date::date as read_date,                                   -- source date, New York = billing day
       convert_timezone('America/New_York', 'UTC', read_ts)::timestamp_ntz       as read_ts_utc,
       convert_timezone('America/New_York', 'UTC', email_sent_ts)::timestamp_ntz as email_sent_ts_utc,
       commit_ts, change_seq, dw_merged_at
from {{ source('silver_readership', 'read_hit_hot') }}
