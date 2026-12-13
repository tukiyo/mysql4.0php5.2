#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_DIR="."
OPENSSL_MODE="3"
ALLOW_EXPIRED=0
APPLY_BASE=1
APPLY_SECURITY=1
APPLY_VERSION=1
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: apply.sh [options]

Apply portable PHP 5.2.17-SecPatched patches to an extracted php-5.2.17 source tree.

Options:
  --src <dir>          Path to extracted php-5.2.17 source directory (default: .)
  --openssl <mode>     OpenSSL patch mode: 3 | 1.1.1 | none (default: 3)
  --allow-expired      Also apply PHP-side expired-certificate bypass patch
                       (applies when --openssl 3; for Apache/mod_ssl use OpenSSL-side patches)
  --no-base            Skip base/ patches (libxml2, gmp, apache 2.4)
  --no-security        Skip security/01..12 CVE backport patches
  --no-version         Skip security/99-php-5.2.17-secpatched-version.patch
  --dry-run            Test patch application without modifying files
  -h, --help           Show this help message
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --src)            SRC_DIR="$2"; shift 2 ;;
    --openssl)        OPENSSL_MODE="$2"; shift 2 ;;
    --allow-expired)  ALLOW_EXPIRED=1; shift ;;
    --no-base)        APPLY_BASE=0; shift ;;
    --no-security)    APPLY_SECURITY=0; shift ;;
    --no-version|--no-esm-version) APPLY_VERSION=0; shift ;;
    --dry-run)        DRY_RUN=1; shift ;;
    -h|--help)        usage; exit 0 ;;
    *)                echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

case "$OPENSSL_MODE" in
  3|1.1.1|1.0|none) ;;
  *) echo "Invalid --openssl mode: $OPENSSL_MODE (expected: 3, 1.1.1, 1.0, none)" >&2; exit 2 ;;
esac

if [ ! -f "$SRC_DIR/main/php_version.h" ]; then
  echo "Error: '$SRC_DIR' does not look like a php-5.2.17 source directory (missing main/php_version.h)." >&2
  exit 1
fi

WORK_DIR="$SRC_DIR"
TMP_DRY=""
if [ "$DRY_RUN" -eq 1 ]; then
  TMP_DRY="$(mktemp -d)"
  trap 'rm -rf "$TMP_DRY"' EXIT
  cp -a "$SRC_DIR/." "$TMP_DRY/"
  WORK_DIR="$TMP_DRY"
  echo "[php-5.2.17] Dry-run mode: testing full sequential patch stack in temporary copy"
fi

run_patch() {
  local level="$1"
  local file="$2"
  shift 2
  echo "[php-5.2.17] Applying $(basename "$file") ($level)"
  (cd "$WORK_DIR" && patch "$level" "$@" < "$file")
}

if [ "$APPLY_BASE" -eq 1 ]; then
  for p in php-5.2.17.patch gmp.patch php_functions.patch; do
    run_patch -p0 "$SCRIPT_DIR/base/$p"
  done
fi

case "$OPENSSL_MODE" in
  3)
    run_patch -p1 "$SCRIPT_DIR/openssl/php-5.2.17-openssl3.patch"
    if [ "$ALLOW_EXPIRED" -eq 1 ]; then
      run_patch -p1 "$SCRIPT_DIR/openssl/php-5.2.17-openssl3-allow-expired-certificates.patch"
    fi
    ;;
  1.1.1)
    run_patch -p1 "$SCRIPT_DIR/openssl/php-5.2.17-openssl111.patch"
    if [ "$ALLOW_EXPIRED" -eq 1 ]; then
      echo "Note: For OpenSSL 1.1.1, expired-certificate bypass is applied to OpenSSL itself:" >&2
      echo "      $(cd "$SCRIPT_DIR/.." && pwd)/openssl/openssl-1.1.1k-allow-expired-certificates.patch" >&2
    fi
    ;;
  1.0)
    if [ "$ALLOW_EXPIRED" -eq 1 ]; then
      echo "Note: For OpenSSL 1.0.x (CentOS 6), expired-certificate bypass is applied to OpenSSL itself:" >&2
      echo "      files.centos6/allow_expired_certificates/openssl-1.0.1e-58/" >&2
    fi
    ;;
  none)
    ;;
esac

if [ "$APPLY_SECURITY" -eq 1 ]; then
  for p in "$SCRIPT_DIR"/security/[0-8][0-9]-*.patch; do
    [ -f "$p" ] || continue
    run_patch -p1 "$p" --fuzz=0
  done
fi

if [ "$APPLY_VERSION" -eq 1 ]; then
  run_patch -p1 "$SCRIPT_DIR/security/99-php-5.2.17-secpatched-version.patch" --fuzz=0
fi

echo "[php-5.2.17] Done (dry_run=$DRY_RUN, openssl=$OPENSSL_MODE, allow_expired=$ALLOW_EXPIRED)."
