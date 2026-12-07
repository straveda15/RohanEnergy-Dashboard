#!/usr/bin/env bash
# One-time dev setup on the Mac (replaces the Windows kit's START.bat first run):
#   1. installs PHP + MySQL with Homebrew (if missing)
#   2. creates a private MySQL data dir in main/.devdb and imports db/portal-data.sql
#   3. creates the DB user the portal expects, writes site/config.php and site/users.php from the samples
# Safe to re-run: it never touches an existing .devdb, config.php or users.php. To start over: dev/mac/reset.sh
set -euo pipefail
source "$(dirname "$0")/env.sh"
need_brew

for f in "$PHP_FORMULA" "$DB_FORMULA"; do
  brew list --versions "$f" >/dev/null 2>&1 || { echo "Installing $f ..."; brew install "$f"; }
done
mkdir -p "$LOGS"
PREFIX="$(db_prefix)"

# 1. data directory
if [[ ! -d "$DATADIR" ]]; then
  [[ -f "$DUMP" ]] || { echo "Seed dump not found: $DUMP"; exit 1; }
  echo "Creating MySQL data dir in $DATADIR ..."
  if is_mariadb; then
    "$PREFIX/bin/mariadb-install-db" --basedir="$PREFIX" --datadir="$DATADIR" --auth-root-authentication-method=normal >"$LOGS/mysql-init.log" 2>&1
  else
    "$PREFIX/bin/mysqld" --no-defaults --initialize-insecure --basedir="$PREFIX" --datadir="$DATADIR" --innodb-undo-directory="$DATADIR" --log-error="$LOGS/mysql-init.log" >/dev/null 2>&1
    # MySQL 8.0 on macOS: the first start trips over the undo files that --initialize just wrote ("Can't create UNDO
    # tablespace ... already exists"). They are empty at this point, so remove them and let the server recreate them.
    rm -f "$DATADIR"/undo_00* "$DATADIR"/undo_*_trunc.log
  fi
  FRESH=1
else
  FRESH=0
fi

# 2. start MySQL (start.sh does the same; the import needs it running)
"$(dirname "$0")/start.sh" --db-only

# 3. import + grants (first run only)
if [[ "$FRESH" == 1 ]]; then
  echo "Importing $(basename "$DUMP") (about 30 seconds) ..."
  mysql_client --default-character-set=utf8mb4 < "$DUMP"
  mysql_client <<SQL
CREATE USER IF NOT EXISTS '$DB_USER_NAME'@'localhost' IDENTIFIED BY '$DB_USER_PASS';
CREATE USER IF NOT EXISTS '$DB_USER_NAME'@'127.0.0.1' IDENTIFIED BY '$DB_USER_PASS';
GRANT ALL PRIVILEGES ON \`rohangma_DEF_Database_Sheet\`.* TO '$DB_USER_NAME'@'localhost';
GRANT ALL PRIVILEGES ON \`rohangma_Ro_Reference_Sheet\`.* TO '$DB_USER_NAME'@'localhost';
GRANT ALL PRIVILEGES ON \`rohangma_DEF_Database_Sheet\`.* TO '$DB_USER_NAME'@'127.0.0.1';
GRANT ALL PRIVILEGES ON \`rohangma_Ro_Reference_Sheet\`.* TO '$DB_USER_NAME'@'127.0.0.1';
FLUSH PRIVILEGES;
SQL
  echo "Imported."
fi

# 4. site/config.php and site/users.php (never overwritten)
if [[ ! -f "$SITE/config.php" ]]; then
  sed -e "s|define('DB_HOST', 'localhost');|define('DB_HOST', '127.0.0.1;port=$DB_PORT');|" \
      -e "s|define('DB_USER', 'CHANGE_ME');|define('DB_USER', '$DB_USER_NAME');|" \
      -e "s|define('DB_PASS', 'CHANGE_ME');|define('DB_PASS', '$DB_USER_PASS');|" \
      -e "s|^// define('APP_TEST_HOOKS', true);|define('APP_TEST_HOOKS', true);|" \
      "$SITE/config.sample.php" > "$SITE/config.php"
  echo "Wrote site/config.php (dev)."
fi
[[ -f "$SITE/users.php" ]] || { cp "$SITE/users.sample.php" "$SITE/users.php"; echo "Wrote site/users.php (seed accounts)."; }

echo
echo "Setup done. Start the portal with:  dev/mac/start.sh        (add --lan to reach it from a real phone)"
