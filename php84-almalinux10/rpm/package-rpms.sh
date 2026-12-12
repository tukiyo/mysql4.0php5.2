#!/bin/bash
set -euo pipefail

TOPDIR=/root/rpmbuild
OUTDIR=/build
SPECDIR=/usr/local/src/rpm-specs
mkdir -p "$TOPDIR"/{BUILD,BUILDROOT,RPMS,SOURCES,SPECS,SRPMS} "$OUTDIR"

EXT_DIR="$(php-config --extension-dir)"

QA_RPATHS=0x003F rpmbuild --define "_topdir $TOPDIR" --define "dist .el10" -bb "$SPECDIR/php8.4-mysql40.spec"
QA_RPATHS=0x003F rpmbuild --define "_topdir $TOPDIR" --define "dist .el10" -bb "$SPECDIR/php8.4-php52-compat.spec"

cp -a "$TOPDIR"/RPMS/*/*.rpm "$OUTDIR"/
cp -a "${EXT_DIR}/mysql40.so" "$OUTDIR"/mysql40.so
ls -lh "$OUTDIR"
