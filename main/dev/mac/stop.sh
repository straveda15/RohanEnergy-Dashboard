#!/usr/bin/env bash
# Stop the PHP dev server and MySQL started by start.sh (like the kit's STOP.bat).
set -uo pipefail
source "$(dirname "$0")/env.sh"
if [[ -f "$LOGS/php.pid" ]]; then
  kill "$(cat "$LOGS/php.pid")" 2>/dev/null && echo "PHP stopped."
  rm -f "$LOGS/php.pid"
fi
# the worker processes of `php -S` (PHP_CLI_SERVER_WORKERS) can outlive the parent
pkill -f -- "-S [0-9.]*:$WEB_PORT -t $SITE" 2>/dev/null || true
if port_open "$DB_PORT"; then
  "$(db_prefix)/bin/mysqladmin" --host=127.0.0.1 --port="$DB_PORT" --user=root shutdown && echo "MySQL stopped cleanly."
fi
