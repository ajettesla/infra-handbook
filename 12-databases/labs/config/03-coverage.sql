SELECT h.hostname,
       COUNT(e.event_id) AS event_count,
       COUNT(e.actor) AS named_events,
       SUM(CASE WHEN e.outcome = 'FAIL' THEN 1 ELSE 0 END) AS failures
FROM hosts AS h
LEFT JOIN auth_events AS e ON e.host_id = h.host_id
GROUP BY h.host_id, h.hostname
ORDER BY h.host_id;
