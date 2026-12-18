-- Freshness per feed (minutes since last commit landed in SILVER)
select entity, datediff(minute, max_commit_ts, current_timestamp()) as lag_min
from OPS.MONITOR.V_FEED_LAST_COMMIT order by lag_min desc;

-- Streams close to going stale
show streams in account;
select "name", "stale_after" from table(result_scan(last_query_id()))
where "stale_after" < dateadd(day, 7, current_timestamp());

-- Task failures in the last 24 hours
select name, state, error_message, scheduled_time
from table(OPS.information_schema.task_history(scheduled_time_range_start => dateadd(hour, -24, current_timestamp())))
where state = 'FAILED';

-- Copy errors per pipe in the last 24 hours
select pipe_name, file_name, error_count, first_error_message
from snowflake.account_usage.copy_history
where last_load_time >= dateadd(hour, -24, current_timestamp()) and error_count > 0;

-- Credits by query tag domain, last 30 days
select parse_json(q.query_tag):domain::string as domain, sum(a.credits_attributed_compute) as credits
from snowflake.account_usage.query_attribution_history a
join snowflake.account_usage.query_history q using (query_id)
where a.start_time >= dateadd(day, -30, current_date) group by 1 order by 2 desc;

-- BI queuing by hour
select date_trunc(hour, start_time) h, avg(avg_queued_load) queued, avg(avg_running) running
from snowflake.account_usage.warehouse_load_history
where warehouse_name = 'WH_BI' and start_time >= dateadd(day, -7, current_date) group by 1 order by 1;

-- Checkpoint lag per model: how far behind the last published point is SILVER (new)
select c.model_name, c.clock, c.committed_hwm,
       datediff(minute, c.committed_hwm, (select max(merged_at) from OPS.MONITOR.MERGE_RUN_LOG where status = 'SUCCESS')) as lag_min
from OPS.DBT.MODEL_CHECKPOINT c where c.clock = 'MERGE' order by lag_min desc;

-- Publish outcomes in the last 24 hours (new)
select run_group, status, count(*), max(ended_at) from OPS.DBT.PUBLISH_LOG
where started_at >= dateadd(hour, -24, current_timestamp()) group by 1, 2;

-- Inferred members waiting for attributes (new)
select golden_client_id, inferred_created_at from GOLD.CONFORMED.DIM_CLIENT
where is_current and is_inferred and inferred_created_at < dateadd(day, -7, current_date);
