#!/usr/bin/env bash
# Load the SQL basics demo schema, rows and queries into MySQL/MariaDB.
# Usage: ./load-demo.sh <database> [mysql-user]
set -euo pipefail

DB="${1:?Usage: $0 <database> [mysql-user]}"
USER="${2:-root}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

mysql -u "$USER" -p -e "CREATE DATABASE IF NOT EXISTS \`$DB\`;"
mysql -u "$USER" -p "$DB" < "$ROOT/configs/01-schema.sql"
mysql -u "$USER" -p "$DB" < "$ROOT/configs/02-seed.sql"
mysql -u "$USER" -p "$DB" < "$ROOT/configs/03-queries.sql"
