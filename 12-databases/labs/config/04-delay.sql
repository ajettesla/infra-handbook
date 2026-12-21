WITH timeline AS (
    SELECT host_id, event_id, occurred_s, received_s,
           LAG(occurred_s) OVER (
               PARTITION BY host_id ORDER BY occurred_s, event_id
           ) AS prev_event_s,
           LAG(received_s) OVER (
               PARTITION BY host_id ORDER BY received_s, event_id
           ) AS prev_arrival_s
    FROM auth_events
)
SELECT host_id, event_id, received_s - occurred_s AS delay_s,
       occurred_s - prev_event_s AS event_gap_s,
       received_s - prev_arrival_s AS arrival_gap_s
FROM timeline
ORDER BY host_id, occurred_s, event_id;
