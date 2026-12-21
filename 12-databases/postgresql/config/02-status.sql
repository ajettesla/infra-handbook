-- Read-only overview. Query text is deliberately excluded.
SELECT current_user, session_user, current_database(), current_schema();
SELECT pid, datname, usename, application_name, state, wait_event_type, wait_event,
       clock_timestamp() - xact_start AS transaction_age,
       pg_blocking_pids(pid) AS blocked_by
FROM pg_stat_activity
WHERE datname = current_database()
ORDER BY xact_start NULLS LAST;

SELECT schemaname, relname, n_live_tup, n_dead_tup, last_autovacuum, last_analyze
FROM pg_stat_user_tables WHERE schemaname = 'telemetry'
ORDER BY relname;

SELECT name, setting, unit, source, pending_restart
FROM pg_settings
WHERE name IN ('logging_collector', 'log_destination', 'log_connections',
               'log_disconnections', 'log_min_duration_statement', 'log_lock_waits',
               'log_line_prefix', 'max_connections')
ORDER BY name;
