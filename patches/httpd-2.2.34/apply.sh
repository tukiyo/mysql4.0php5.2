#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SRC_DIR="."
WITH_OPENSSL=1
WITH_VERSION=1
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: apply.sh [options]

Options:
  --src DIR        Path to extracted httpd-2.2.34 source directory (default: .)
  --no-openssl     Skip OpenSSL 1.1.1 / 3.x compatibility patch (for OpenSSL 1.0.x builds)
  --no-version     Skip 99-httpd-2.2.34-secpatched-version.patch (-SecPatched banner)
  --dry-run        Check patch applicability without modifying files
  -h, --help       Show this help
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --src)        SRC_DIR="$2"; shift 2 ;;
    --no-openssl) WITH_OPENSSL=0; shift ;;
    --no-version) WITH_VERSION=0; shift ;;
    --dry-run)    DRY_RUN=1; shift ;;
    -h|--help)    usage; exit 0 ;;
    *)            echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
done

if [ ! -f "$SRC_DIR/include/ap_release.h" ]; then
  echo "ERROR: $SRC_DIR does not look like an httpd-2.2.34 source tree" >&2
  exit 1
fi

PATCH_OPTS="-p1 --fuzz=0"
if [ "$DRY_RUN" -eq 1 ]; then
  PATCH_OPTS="$PATCH_OPTS --dry-run"
fi

apply_one() {
  local p="$1"
  echo "==> Applying $(basename "$p")"
  (cd "$SRC_DIR" && patch $PATCH_OPTS < "$p")
}

if [ "$WITH_OPENSSL" -eq 1 ]; then
  apply_one "$SCRIPT_DIR/openssl/httpd-2.2.34-openssl111-3.patch"
fi

for p in "$SCRIPT_DIR"/security/[0-9][0-9]-*.patch; do
  base="$(basename "$p")"
  if [ "$WITH_VERSION" -eq 0 ] && [ "${base#99-}" != "$base" ]; then
    continue
  fi
  apply_one "$p"
done

echo "All selected httpd-2.2.34 patches applied cleanly."
