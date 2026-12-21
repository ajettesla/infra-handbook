#!/usr/bin/env bash
# Run ONLY inside the isolated, network-disabled test container in the guide.
set -euo pipefail
umask 077
unset CDPATH MYSQL_PWD MYSQL_HOST MYSQL_TCP_PORT
export LC_ALL=C
if [[ ${1:-} != --isolated-container || $(id -un) != mysql ]]; then
  echo 'Use the documented disposable container as its mysql OS user.' >&2
  exit 2
fi
base=$(cd -- "$(dirname -- "$0")/../.." && pwd -P)
tmp=$(mktemp -d /tmp/hb-db.XXXXXXXX)
export MYSQL_UNIX_PORT="$tmp/server.sock"
pid=
cleanup() {
  if [[ -n $pid ]]; then
    kill -TERM "$pid" 2>/dev/null || true
    wait "$pid" || true
  fi
  rm -rf -- "$tmp"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir "$tmp/data"
if command -v mariadbd >/dev/null; then
  export DB_CLIENT=mariadb
  server=mariadbd
  admin=mysql
  mariadb-install-db --no-defaults --datadir="$tmp/data" --auth-root-authentication-method=socket \
    --auth-root-socket-user=mysql >"$tmp/bootstrap.log"
  extra=()
else
  export DB_CLIENT=mysql
  server=mysqld
  admin=root
  # The initial account exists only in an isolated test directory, reachable
  # through this private socket. No TCP or X Protocol listener is opened.
  mysqld --no-defaults --initialize-insecure --datadir="$tmp/data" >"$tmp/bootstrap.log" 2>&1 ||
    { tail "$tmp/bootstrap.log" >&2; exit 1; }
  extra=(--mysqlx=OFF)
fi
"$server" --no-defaults --skip-networking --datadir="$tmp/data" --socket="$MYSQL_UNIX_PORT" \
  --pid-file="$tmp/server.pid" "${extra[@]}" >"$tmp/server.log" 2>&1 &
pid=$!
db() {
  "$DB_CLIENT" --no-defaults --protocol=SOCKET --socket="$MYSQL_UNIX_PORT" \
    --user="$admin" --batch --skip-column-names "$@"
}
for ((i=0; i<60; i++)); do
  if db -e 'SELECT 1' >/dev/null 2>&1; then break; fi
  sleep 1
done
db -e 'SELECT VERSION()' || { tail -30 "$tmp/server.log" >&2; exit 1; }
demo="$base/sql/scripts/load-demo.sh"
bash "$demo" training "$admin" --socket-auth >"$tmp/output"
[[ $(db training -e 'SELECT COUNT(*) FROM student') == 8 ]]
[[ $(db training -e "SELECT COUNT(*) FROM student WHERE major='phy'") == 2 ]]
db training -e "UPDATE student SET name='preserved' WHERE student_id=1"
if bash "$demo" training "$admin" --socket-auth >"$tmp/repeat" 2>&1; then exit 1; fi
grep -q '1007' "$tmp/repeat"
[[ $(db training -e 'SELECT name FROM student WHERE student_id=1') == preserved ]]
if bash "$demo" bad-name "$admin" --socket-auth >"$tmp/reject" 2>&1; then exit 1; fi
echo 'PASS student results, invalid name and repeat-load protection'
db -e 'CREATE DATABASE telemetry'
for name in 01-schema 02-fixtures; do db telemetry < "$base/labs/config/$name.sql"; done
db telemetry < "$base/labs/config/03-coverage.sql" >"$tmp/coverage"
grep -qx $'idle01\t0\t0\t0' "$tmp/coverage"
db telemetry < "$base/labs/config/04-delay.sql" >"$tmp/delay"
grep -qx $'3\t107\t90\tNULL\t70' "$tmp/delay"
[[ $(db telemetry < "$base/labs/config/05-sequence.sql") == $'104\t1\talex\t192.0.2.10\t3' ]]
echo 'PASS coverage, timing and security reports'

# Test a limited account on the private socket and restore to an unused schema.
# This container has no network, no other clients and a private temporary data dir.
db -e "CREATE USER 'lesson_reader'@'localhost';
       GRANT SELECT ON telemetry.auth_events TO 'lesson_reader'@'localhost';"
reader() {
  "$DB_CLIENT" --no-defaults --protocol=SOCKET --socket="$MYSQL_UNIX_PORT" \
    --user=lesson_reader --batch --skip-column-names telemetry "$@"
}
[[ $(reader -e 'SELECT COUNT(*) FROM auth_events') == 9 ]]
if reader -e 'DELETE FROM auth_events WHERE event_id=101' 2>"$tmp/denied"; then exit 1; fi
grep -q '1142' "$tmp/denied"
echo 'PASS limited reader and denied delete'
if [[ "$DB_CLIENT" == mariadb ]]; then
  dump=mariadb-dump
else
  dump=mysqldump
fi
"$dump" --no-defaults --protocol=SOCKET --socket="$MYSQL_UNIX_PORT" --user="$admin" \
  --single-transaction --routines --events --triggers --skip-add-drop-table telemetry >"$tmp/telemetry.sql"
db -e 'CREATE DATABASE restored'
db restored <"$tmp/telemetry.sql"
[[ $(db restored -e 'SELECT COUNT(*) FROM auth_events') == 9 ]]
[[ $(db restored < "$base/labs/config/05-sequence.sql") == $'104\t1\talex\t192.0.2.10\t3' ]]
if reader -e 'SELECT COUNT(*) FROM restored.auth_events' 2>"$tmp/denied"; then exit 1; fi
grep -q '1142' "$tmp/denied"
echo 'PASS dump, independent restore and database-specific grant boundary'

