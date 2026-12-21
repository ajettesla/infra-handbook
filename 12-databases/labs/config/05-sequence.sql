-- One match per success. The lower boundary is included, the upper excluded.
SELECT s.event_id AS success_id, s.host_id, s.actor, s.source_ip,
       COUNT(*) AS preceding_failures
FROM auth_events AS s
JOIN auth_events AS f
  ON f.host_id = s.host_id AND f.actor = s.actor
 AND f.source_ip = s.source_ip
 AND f.occurred_s >= s.occurred_s - 60
 AND f.occurred_s < s.occurred_s
WHERE s.outcome = 'OK' AND f.outcome = 'FAIL'
GROUP BY s.event_id, s.host_id, s.actor, s.source_ip
HAVING COUNT(*) >= 3
ORDER BY s.event_id;
