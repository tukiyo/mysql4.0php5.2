#!/bin/bash
# =============================================================================
# rebuild_mysql40.sh — Post-dnf-upgrade one-command rebuild & verify for mysql40.so
#
# Run this after `dnf upgrade php8.4-*` updates PHP 8.4.x on AlmaLinux 10:
#   /usr/local/sbin/rebuild_mysql40.sh [--restart]
#
# Optional live MySQL 4.0 smoke-test environment variables:
#   MYSQL40_TEST_HOST="127.0.0.1:3306"   (or ":/var/lib/mysql/mysqld.sock")
#   MYSQL40_TEST_USER="root"
#   MYSQL40_TEST_PASS=""
#   MYSQL40_TEST_DB=""
# =============================================================================
set -euo pipefail

SRC_BASE="${MYSQL40_SRC_BASE:-/usr/src/php8.4-mysql40}"
EXT_SRC="${SRC_BASE}/ext-mysql40"
CLIENT_DIR="${SRC_BASE}/mysql40-client"
DO_RESTART=0

for arg in "$@"; do
  case "$arg" in
    --restart) DO_RESTART=1 ;;
    -h|--help)
      echo "Usage: $0 [--restart]"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 2
      ;;
  esac
done

PHP_BIN="$(command -v php || true)"
PHPIZE_BIN="$(command -v phpize || true)"
PHP_CONFIG_BIN="$(command -v php-config || true)"

if [ -z "$PHP_BIN" ] || [ -z "$PHPIZE_BIN" ] || [ -z "$PHP_CONFIG_BIN" ]; then
  echo "ERROR: php / phpize / php-config not found. Install AlmaLinux 10 AppStream packages:" >&2
  echo "  dnf install -y php8.4-cli php8.4-devel gcc make autoconf" >&2
  exit 1
fi

if [ ! -f "$EXT_SRC/config.m4" ] || [ ! -f "$CLIENT_DIR/lib/mysql/libmysqlclient.a" ]; then
  echo "ERROR: Required build sources not found under $SRC_BASE" >&2
  echo "  Expected: $EXT_SRC/config.m4 and $CLIENT_DIR/lib/mysql/libmysqlclient.a" >&2
  exit 1
fi

EXT_DIR="$("$PHP_CONFIG_BIN" --extension-dir)"
echo "=== [1/4] Detected PHP environment ==="
"$PHP_BIN" -v | head -n 1
echo "phpize:        $PHPIZE_BIN"
echo "php-config:    $PHP_CONFIG_BIN"
echo "extension_dir: $EXT_DIR"
echo "source_dir:    $EXT_SRC"
echo "static_client: $CLIENT_DIR/lib/mysql/libmysqlclient.a"

echo "=== [2/4] Rebuilding mysql40.so via phpize ==="
WORKDIR="$(mktemp -d /tmp/rebuild-mysql40.XXXXXX)"
trap 'rm -rf "$WORKDIR"' EXIT
cp -a "$EXT_SRC/." "$WORKDIR/"
cd "$WORKDIR"
"$PHPIZE_BIN" --clean >/dev/null 2>&1 || true
"$PHPIZE_BIN"
./configure --with-php-config="$PHP_CONFIG_BIN" --with-mysql40="$CLIENT_DIR"
make -j"$(nproc)"
install -m 0755 modules/mysql40.so "${EXT_DIR}/mysql40.so"

echo "=== [3/4] Verifying static linking & symbol isolation ==="
echo "--- ldd ${EXT_DIR}/mysql40.so ---"
ldd "${EXT_DIR}/mysql40.so"
if ldd "${EXT_DIR}/mysql40.so" | grep -qiE 'libmysqlclient|libmariadb|libssl|libcrypto'; then
  echo "FAIL: mysql40.so unexpectedly links dynamic MySQL/MariaDB/OpenSSL libraries!" >&2
  exit 1
fi
echo "--- Exported dynamic symbols (must only be get_module / mysql40_module_entry) ---"
nm -D --defined-only "${EXT_DIR}/mysql40.so"
if nm -D --defined-only "${EXT_DIR}/mysql40.so" | grep -qE ' T (mysql_real_connect|mysql_init|scramble_323)$'; then
  echo "FAIL: libmysqlclient internal symbols leaked into dynamic symbol table!" >&2
  exit 1
fi

echo "=== [4/4] Verifying PHP module load & MySQL 4.0 connectivity ==="
"$PHP_BIN" -m | grep -qx mysql40
"$PHP_BIN" --ri mysql40
"$PHP_BIN" -r '
  foreach (array("mysql_connect","mysql_pconnect","mysql_query","mysql_fetch_assoc","mysql_real_escape_string","mysql_close") as $fn) {
    if (!function_exists($fn)) { fwrite(STDERR, "MISSING: $fn\n"); exit(1); }
  }
  echo "OK: mysql40.so loaded (Client API=" . mysql_get_client_info() . ")\n";
'

# Run live MySQL 4.0 connectivity test if configured or local socket exists
TEST_HOST="${MYSQL40_TEST_HOST:-}"
TEST_USER="${MYSQL40_TEST_USER:-root}"
TEST_PASS="${MYSQL40_TEST_PASS:-}"
TEST_DB="${MYSQL40_TEST_DB:-}"

if [ -z "$TEST_HOST" ] && [ -S /var/lib/mysql/mysqld.sock ]; then
  TEST_HOST=":/var/lib/mysql/mysqld.sock"
fi

if [ -n "$TEST_HOST" ]; then
  echo "--- Live MySQL 4.0 smoke test (host=$TEST_HOST user=$TEST_USER) ---"
  MYSQL40_TEST_HOST="$TEST_HOST" MYSQL40_TEST_USER="$TEST_USER" MYSQL40_TEST_PASS="$TEST_PASS" MYSQL40_TEST_DB="$TEST_DB" \
  "$PHP_BIN" -r '
    $h = getenv("MYSQL40_TEST_HOST");
    $u = getenv("MYSQL40_TEST_USER");
    $p = getenv("MYSQL40_TEST_PASS");
    $d = getenv("MYSQL40_TEST_DB");
    $c = mysql_connect($h, $u, $p);
    if (!$c || !is_resource($c)) { fwrite(STDERR, "CONNECT FAILED: " . mysql_error() . "\n"); exit(1); }
    if ($d !== "" && !mysql_select_db($d, $c)) { fwrite(STDERR, "SELECT_DB FAILED: " . mysql_error($c) . "\n"); exit(2); }
    $r = mysql_query("SELECT VERSION()", $c);
    if (!$r || !is_resource($r)) { fwrite(STDERR, "QUERY FAILED: " . mysql_error($c) . "\n"); exit(3); }
    $row = mysql_fetch_row($r);
    echo "LIVE_MYSQL40_OK: version=" . $row[0] . " is_resource(conn)=" . (is_resource($c)?"true":"false") . " is_resource(res)=" . (is_resource($r)?"true":"false") . "\n";
    mysql_free_result($r);
    mysql_close($c);
  '
else
  echo "INFO: Skipping live DB query test (no /var/lib/mysql/mysqld.sock and MYSQL40_TEST_HOST unset)."
fi

if [ "$DO_RESTART" -eq 1 ]; then
  for svc in php-fpm httpd; do
    if command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet "$svc" 2>/dev/null; then
      echo "Restarting $svc..."
      systemctl restart "$svc"
    fi
  done
fi

echo "SUCCESS: mysql40.so rebuilt and verified for $("$PHP_BIN" -r 'echo PHP_VERSION;')."
