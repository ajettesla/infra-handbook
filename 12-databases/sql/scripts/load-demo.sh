#!/usr/bin/env bash
# Usage: bash load-demo.sh NEW_DATABASE [DB_USER] [--socket-auth]
# This lab connects to a local Unix socket. Never reuse a production server.
set -euo pipefail
unset CDPATH
export LC_ALL=C
if (( $# < 1 || $# > 3 )); then
  echo 'Usage: bash load-demo.sh NEW_DATABASE [DB_USER] [--socket-auth]' >&2
  exit 2
fi
db=$1
db_user=${2:-$(id -un)}
if [[ ! $db =~ ^[a-zA-Z][a-zA-Z0-9_]{0,63}$ ]]; then
  echo 'Use a letter followed by letters, numbers or underscores, up to 64 characters.' >&2
  exit 2
fi
client=${DB_CLIENT:-mysql}
case "$client" in mysql|mariadb) ;; *) echo 'DB_CLIENT must be mysql or mariadb.' >&2; exit 2 ;; esac
args=(--no-defaults --protocol=SOCKET --user="$db_user" --batch --skip-force)
if [[ -n ${MYSQL_UNIX_PORT:-} ]]; then args+=(--socket="$MYSQL_UNIX_PORT"); fi
case "${3:-}" in
  '') args+=(--password) ;;
  --socket-auth) ;; # Only when the local server supplies authentication.
  *) echo 'Unknown option.' >&2; exit 2 ;;
esac
root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
files=("$root/config/01-schema.sql" "$root/config/02-seed.sql" "$root/config/03-queries.sql")
for file in "${files[@]}"; do
  [[ -s "$file" ]] || { echo "Missing $file" >&2; exit 1; }
done
# Batch mode stops on the first error. CREATE fails if the database exists.
{
  printf 'CREATE DATABASE %s;\nUSE %s;\n' "\`$db\`" "\`$db\`"
  cat "${files[0]}"
  printf '\nSTART TRANSACTION;\n'
  cat "${files[1]}"
  printf '\nCOMMIT;\n'
  cat "${files[2]}"
  printf '\nSELECT COUNT(*) AS total_rows FROM student;\n'
} | "$client" "${args[@]}"
