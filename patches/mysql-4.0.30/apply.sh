#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_DIR="."
WITH_GEN_LEX_HASH=0
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: apply.sh [options]

Apply portable MySQL 4.0.30 patches to an extracted mysql-4.0.30 source tree.

Options:
  --src <dir>           Path to extracted mysql-4.0.30 source directory (default: .)
  --with-gen-lex-hash   Also apply optional/gen_lex_hash.cc.patch (-p0)
  --dry-run             Test patch application without modifying files
  -h, --help            Show this help message
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --src)               SRC_DIR="$2"; shift 2 ;;
    --with-gen-lex-hash) WITH_GEN_LEX_HASH=1; shift ;;
    --dry-run)           DRY_RUN=1; shift ;;
    -h|--help)           usage; exit 0 ;;
    *)                   echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

if [ ! -f "$SRC_DIR/sql/mysql_priv.h" ]; then
  echo "Error: '$SRC_DIR' does not look like a mysql-4.0.30 source directory (missing sql/mysql_priv.h)." >&2
  exit 1
fi

PATCH_EXTRA=()
if [ "$DRY_RUN" -eq 1 ]; then
  PATCH_EXTRA+=(--dry-run)
fi

echo "[mysql-4.0.30] Applying mysql-4.0.30-y2106-uint32-timestamp.patch (-p1 --fuzz=0)"
(cd "$SRC_DIR" && patch -p1 --fuzz=0 ${PATCH_EXTRA[@]+"${PATCH_EXTRA[@]}"} < "$SCRIPT_DIR/mysql-4.0.30-y2106-uint32-timestamp.patch")

if [ "$WITH_GEN_LEX_HASH" -eq 1 ]; then
  echo "[mysql-4.0.30] Applying optional/gen_lex_hash.cc.patch (-p0)"
  (cd "$SRC_DIR" && patch -p0 ${PATCH_EXTRA[@]+"${PATCH_EXTRA[@]}"} < "$SCRIPT_DIR/optional/gen_lex_hash.cc.patch")
fi

echo "[mysql-4.0.30] Done (dry_run=$DRY_RUN, with_gen_lex_hash=$WITH_GEN_LEX_HASH)."
