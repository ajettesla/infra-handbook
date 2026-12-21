-- Fresh practice cluster only. No login credentials are created.
CREATE ROLE lab_owner NOLOGIN;
CREATE ROLE lab_reader NOLOGIN;
CREATE ROLE lab_writer NOLOGIN;
CREATE ROLE lab_app NOLOGIN;
GRANT lab_reader TO lab_app;

REVOKE CREATE ON SCHEMA public FROM PUBLIC;
CREATE SCHEMA telemetry AUTHORIZATION lab_owner;
REVOKE ALL ON SCHEMA telemetry FROM PUBLIC;
GRANT USAGE ON SCHEMA telemetry TO lab_reader, lab_writer;

-- These defaults apply only to future tables created by lab_owner.
ALTER DEFAULT PRIVILEGES FOR ROLE lab_owner IN SCHEMA telemetry
  GRANT SELECT ON TABLES TO lab_reader;

SET ROLE lab_owner;
SET search_path TO telemetry, pg_catalog;
\ir ../../labs/config/01-schema.sql
\ir ../../labs/config/02-fixtures.sql
RESET ROLE;

-- Ingest may insert only the specified event fields. No UPDATE or DELETE.
GRANT INSERT (event_id, host_id, source_record, actor, source_ip,
              outcome, occurred_s, received_s)
  ON telemetry.auth_events TO lab_writer;
RESET search_path;
