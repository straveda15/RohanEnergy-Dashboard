# Shared settings for the Mac dev scripts (sourced, not run). Override any of them in the environment.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SITE="$ROOT/site"
LOGS="$ROOT/logs"
DUMP="${DUMP:-$ROOT/db/portal-data.sql}"
DATADIR="${DATADIR:-$ROOT/.devdb}"

DB_PORT="${DB_PORT:-3307}"          # same ports as the Windows kit
WEB_PORT="${WEB_PORT:-8100}"
DB_USER_NAME="rohangma_databaseadmin"
DB_USER_PASS="localtest"            # dev only: never reuse on staging / prod
DB_TZ="${DB_TZ:-+05:30}"            # the kit ran on a PC in India (MySQL NOW() = IST). Set to the live server's zone once known.

# Homebrew formulas. Set DB_FORMULA to match the live server (project kit ships MySQL 5.7.44 (no Homebrew formula); mysql@8.0 is the closest, e.g. mysql@8.4, mariadb@10.11) once known.
PHP_FORMULA="${PHP_FORMULA:-php@8.2}"
DB_FORMULA="${DB_FORMULA:-mysql@8.0}"

need_brew() {
  command -v brew >/dev/null 2>&1 || { echo "Homebrew is not installed. See main/dev/mac/README.md"; exit 1; }
}
php_bin() { echo "$(brew --prefix "$PHP_FORMULA")/bin/php"; }
db_prefix() { brew --prefix "$DB_FORMULA"; }
is_mariadb() { [[ "$DB_FORMULA" == mariadb* ]]; }
mysql_client() { "$(db_prefix)/bin/mysql" --host=127.0.0.1 --port="$DB_PORT" --user=root "$@"; }
port_open() { nc -z 127.0.0.1 "$1" >/dev/null 2>&1; }
