#!/usr/bin/env bash
# Disposable cluster with a private Unix socket. Requires a non-root OS account.
set -euo pipefail
umask 077
if (( EUID == 0 )); then echo 'Run as a non-root user.' >&2; exit 2; fi
for name in initdb pg_ctl psql pg_dump pg_restore createdb; do
  command -v "$name" >/dev/null || { echo "Missing $name in PATH" >&2; exit 2; }
done
unset CDPATH
here=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
samples="$here/../labs/config"
tmp=$(mktemp -d /tmp/handbook-pg.XXXXXXXX)
cleanup() {
  if [[ -s "$tmp/data/postmaster.pid" ]]; then
    pg_ctl -s -D "$tmp/data" -m fast -w stop || { echo "Inspect $tmp" >&2; return; }
  fi
  rm -rf -- "$tmp"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
for var in "${!PG@}"; do unset "$var"; done
export PGHOST="$tmp" PGDATABASE=postgres PGUSER="$(id -un)" PGAPPNAME=handbook-check
export LC_ALL=C PGCONNECT_TIMEOUT=5
initdb -D "$tmp/data" --no-locale -E UTF8 --auth-local=peer --auth-host=reject >"$tmp/init.log"
cat >> "$tmp/data/postgresql.conf" <<EOF
listen_addresses = ''
unix_socket_directories = '$tmp'
EOF
cat "$here/config/logging-16.conf" >> "$tmp/data/postgresql.conf"
if ! pg_ctl -D "$tmp/data" -l "$tmp/server.log" -w -s start; then
  tail -20 "$tmp/server.log" >&2
  exit 1
fi
psql -XAtqc 'SHOW server_version'
createdb practice
export PGDATABASE=practice
run_sql() { psql -X -q -v ON_ERROR_STOP=1 "$@"; }
run_sql -f "$here/config/01-roles.sql"
run_sql -f "$here/config/02-status.sql" > "$tmp/status"
[[ $(run_sql -Atc 'SET ROLE lab_app; SELECT count(*) FROM telemetry.auth_events') == 9 ]]
if run_sql -c "SET ROLE lab_app; DELETE FROM telemetry.auth_events WHERE event_id=101" 2>"$tmp/denied"; then
  echo 'Reader unexpectedly changed data' >&2; exit 1
fi
grep -q 'permission denied for table auth_events' "$tmp/denied"
run_sql -c "BEGIN; SET LOCAL ROLE lab_writer;
  INSERT INTO telemetry.auth_events VALUES (110,1,8,'test','192.0.2.44','OK',100,101);
  ROLLBACK;"
run_sql -c "SET ROLE lab_owner; CREATE TABLE telemetry.later (id int);"
[[ $(run_sql -Atc "SELECT has_table_privilege('lab_reader','telemetry.later','SELECT')") == t ]]
run_sql -c 'SELECT pg_sleep(0.65)' >/dev/null
grep -E 'duration: .*statement: SELECT pg_sleep' "$tmp/server.log" >/dev/null
echo 'PASS slow query captured with the handbook logging configuration'
echo 'PASS reader, denied delete, writer rollback and future grants'
report() {
  run_sql -At -c 'SET ROLE lab_app; SET search_path TO telemetry,pg_catalog' -f "$samples/$1.sql"
}
[[ $(report 03-coverage | tail -1) == 'idle01|0|0|0' ]]
grep -qx '3|107|90||70' <<<"$(report 04-delay)"
[[ $(report 05-sequence) == '104|1|alex|192.0.2.10|3' ]]
echo 'PASS coverage, ingest gap and security sequence'
pg_dump -Fc -f "$tmp/practice.dump" practice
createdb restored
pg_restore --exit-on-error --single-transaction -d restored "$tmp/practice.dump"
export PGDATABASE=restored
[[ $(report 05-sequence) == '104|1|alex|192.0.2.10|3' ]]
[[ $(run_sql -Atc "SELECT count(*) FROM telemetry.auth_events") == 9 ]]
[[ $(run_sql -Atc "SELECT has_table_privilege('lab_app','telemetry.auth_events','DELETE')") == f ]]
grep -q 'permission denied for table auth_events' "$tmp/server.log"
echo 'PASS independent database restore, grants and logged denial'
