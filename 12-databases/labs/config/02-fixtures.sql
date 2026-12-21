-- Fictional events. 1735689600 is 2025-01-01 00:00:00 UTC.
INSERT INTO hosts (host_id, hostname, zone) VALUES
    (1, 'dc01', 'identity'),
    (2, 'fs01', 'files'),
    (3, 'db01', 'data'),
    (4, 'idle01', 'data');

INSERT INTO auth_events
    (event_id, host_id, source_record, actor, source_ip, outcome, occurred_s, received_s)
VALUES
    (101, 1, 1, 'alex',   '192.0.2.10',     'FAIL', 1735689600, 1735689602),
    (102, 1, 2, 'alex',   '192.0.2.10',     'FAIL', 1735689610, 1735689613),
    (103, 1, 3, 'alex',   '192.0.2.10',     'FAIL', 1735689620, 1735689625),
    (104, 1, 4, 'alex',   '192.0.2.10',     'OK',   1735689645, 1735689646),
    (105, 2, 1, 'sam',    '198.51.100.20',  'OK',   1735689615, 1735689625),
    (106, 2, 2, NULL,     '198.51.100.21',  'FAIL', 1735689680, 1735689679),
    (107, 3, 1, 'alex',   '192.0.2.10',     'FAIL', 1735689640, 1735689730),
    (108, 3, 2, 'backup', '203.0.113.30',   'OK',   1735689660, 1735689660),
    (109, 3, 3, 'alex',   '192.0.2.10',     'OK',   1735689640, 1735689660);

INSERT INTO case_notes (note_id, event_id, note_text) VALUES
    (1, 101, 'Received the source record'),
    (2, 101, 'Confirmed the lab identity'),
    (3, 104, 'Reviewed the successful sign-in');
