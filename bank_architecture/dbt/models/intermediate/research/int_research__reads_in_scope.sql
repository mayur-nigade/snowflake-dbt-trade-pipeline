-- int_research__reads_in_scope (ephemeral): all current hits of the affected dates (or all hits in backfill mode)
{% if var('backfill_mode', false) %}
select * from {{ ref('stg_readership__read_hit') }}           -- microbatch filters by event_time
{% else %}
select h.* from {{ ref('stg_readership__read_hit') }} h
join {{ ref('int_research__affected_read_dates') }} a using (read_date)
{% endif %}
