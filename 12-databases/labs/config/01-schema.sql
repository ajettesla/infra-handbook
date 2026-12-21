-- One host can report many events. One event can have many notes.
-- IDs are supplied by this lab on purpose. Times are UTC Unix seconds.
CREATE TABLE hosts (
    host_id INTEGER NOT NULL PRIMARY KEY,
    hostname VARCHAR(64) NOT NULL UNIQUE,
    zone VARCHAR(24) NOT NULL
);

CREATE TABLE auth_events (
    event_id INTEGER NOT NULL PRIMARY KEY,
    host_id INTEGER NOT NULL,
    source_record INTEGER NOT NULL,
    actor VARCHAR(64),
    source_ip VARCHAR(45) NOT NULL,
    outcome VARCHAR(8) NOT NULL CHECK (outcome IN ('FAIL', 'OK')),
    occurred_s BIGINT NOT NULL,
    received_s BIGINT NOT NULL,
    CONSTRAINT uq_source UNIQUE (host_id, source_record),
    CONSTRAINT fk_host FOREIGN KEY (host_id) REFERENCES hosts(host_id)
);

CREATE TABLE case_notes (
    note_id INTEGER NOT NULL PRIMARY KEY,
    event_id INTEGER NOT NULL,
    note_text VARCHAR(180) NOT NULL,
    CONSTRAINT fk_event FOREIGN KEY (event_id) REFERENCES auth_events(event_id)
);

CREATE INDEX idx_event_time ON auth_events (host_id, occurred_s, event_id);
CREATE INDEX idx_note_event ON case_notes (event_id);
