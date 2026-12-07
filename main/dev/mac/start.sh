#!/usr/bin/env bash
# Start MySQL (127.0.0.1:3307) and the PHP dev server (port 8100), like the Windows kit's START.bat.
#   start.sh            PHP on 127.0.0.1 only: Mac browser, iOS simulator (localhost) and Android emulator (10.0.2.2)
#   start.sh --lan      PHP on 0.0.0.0: also real phones on the same Wi-Fi (http://<Mac LAN IP>:8100). Dev data only!
#   start.sh --db-only  MySQL only (used by setup.sh)
set -euo pipefail
source "$(dirname "$0")/env.sh"
need_brew
BIND=127.0.0.1; DB_ONLY=0
for a in "$@"; do
  case "$a" in
    --lan) BIND=0.0.0.0 ;;
    --db-only) DB_ONLY=1 ;;
    *) echo "Unknown option $a"; exit 2 ;;
  esac
done
mkdir -p "$LOGS"
[[ -d "$DATADIR" ]] || { echo "No database yet: run dev/mac/setup.sh first."; exit 1; }

if ! port_open "$DB_PORT"; then
  PREFIX="$(db_prefix)"
  "$PREFIX/bin/mysqld" --no-defaults --basedir="$PREFIX" --datadir="$DATADIR" --innodb-undo-directory="$DATADIR" --port="$DB_PORT" --bind-address=127.0.0.1 --mysqlx=OFF \
    --socket="$DATADIR/mysql.sock" --pid-file="$DATADIR/mysqld.pid" --default-time-zone="$DB_TZ" \
    --log-error="$LOGS/mysqld.log" >/dev/null 2>&1 &
  for _ in $(seq 1 60); do port_open "$DB_PORT" && break; sleep 1; done
  port_open "$DB_PORT" || { echo "MySQL did not start - see logs/mysqld.log"; exit 1; }
  echo "MySQL running on 127.0.0.1:$DB_PORT ($DB_FORMULA)"
else
  echo "MySQL already running on $DB_PORT"
fi
[[ "$DB_ONLY" == 1 ]] && exit 0

if ! port_open "$WEB_PORT"; then
  # Same php.ini settings as the kit (scripts/start.ps1). Several workers: the portal polls and opens requests in parallel.
  PHP_CLI_SERVER_WORKERS=4 nohup "$(php_bin)" \
    -d date.timezone=Asia/Kolkata -d display_errors=Off -d log_errors=On -d error_log="$LOGS/php_errors.log" \
    -d upload_max_filesize=20M -d post_max_size=25M \
    -S "$BIND:$WEB_PORT" -t "$SITE" "$ROOT/dev/mac/router-dev.php" >"$LOGS/phpserver.log" 2>&1 &
  echo $! > "$LOGS/php.pid"
  for _ in $(seq 1 10); do port_open "$WEB_PORT" && break; sleep 0.5; done
  port_open "$WEB_PORT" || { echo "PHP did not start - see logs/phpserver.log"; exit 1; }
fi
echo "Portal: http://127.0.0.1:$WEB_PORT/index.html   (Android emulator: http://10.0.2.2:$WEB_PORT)"
if [[ "$BIND" == 0.0.0.0 ]]; then
  IP="$(ipconfig getifaddr en0 2>/dev/null || true)"
  echo "LAN:    http://${IP:-<Mac IP>}:$WEB_PORT   (allow incoming connections for php in macOS Firewall if asked)"
fi
