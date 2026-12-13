#!/bin/bash
set -euo pipefail

TOPDIR=/usr/src/redhat
OUTDIR=/build
mkdir -p "$TOPDIR"/{BUILD,BUILDROOT,RPMS,SOURCES,SPECS,SRPMS} "$OUTDIR"

build_spec_i386() {
  local name="$1"
  cat > "$TOPDIR/SPECS/${name}.spec"
  linux32 rpmbuild --target i386 --define "_topdir $TOPDIR" -bb "$TOPDIR/SPECS/${name}.spec"
}

build_spec_noarch() {
  local name="$1"
  cat > "$TOPDIR/SPECS/${name}.spec"
  linux32 rpmbuild --target noarch --define "_topdir $TOPDIR" -bb "$TOPDIR/SPECS/${name}.spec"
}

# 1. local-re2c-0.16-1 (i386)
build_spec_i386 local-re2c <<'SPEC'
%define debug_package %{nil}
%define __os_install_post %{nil}
Name:           local-re2c
Version:        0.16
Release:        1
Summary:        re2c 0.16 lexer generator for PHP 5.2 build (CentOS 5.11 i386)
License:        Public Domain
Group:          Development/Tools
BuildRoot:      %{_tmppath}/%{name}-%{version}-%{release}-root
AutoReqProv:    no

%description
re2c 0.16 installed under /usr/local for CentOS 5.11 (i386).

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/usr/local/bin
cp -a /usr/local/bin/re2c %{buildroot}/usr/local/bin/re2c
if [ -f /usr/local/share/man/man1/re2c.1 ]; then
  mkdir -p %{buildroot}/usr/local/share/man/man1
  cp -a /usr/local/share/man/man1/re2c.1 %{buildroot}/usr/local/share/man/man1/re2c.1
fi
find %{buildroot} -mindepth 1 \( -type f -o -type l \) | sed "s|^%{buildroot}||" > /tmp/local-re2c.files

%clean
rm -rf %{buildroot}

%files -f /tmp/local-re2c.files
%defattr(-,root,root,-)
SPEC

# 2. local-php-5.2.17-2.sec202612 (i386 — PHP 5.2.17-SecPatched (5.2.17+sec202612))
#    Surgical drop-in replacement for legacy checkinstall local-php-5.2.17-1:
#    - Excludes /usr/local/php/bin/{pear,peardev,pecl,php_beautifier,gen_php_doc.sh} (owned by local-pear)
#    - Excludes /etc/php.ini, /etc/php.d/*, /etc/httpd/conf.d/* (managed externally / by Puppet)
#    - Bumps Release to 2.sec202612 so plain `rpm -Uvh` upgrades cleanly from 5.2.17-1
build_spec_i386 local-php <<'SPEC'
%define debug_package %{nil}
%define __os_install_post %{nil}
Name:           local-php
Version:        5.2.17
Release:        2.sec202612
Summary:        PHP 5.2.17-SecPatched (5.2.17+sec202612) with CVE 01..12 backports for CentOS 5.11 i386
License:        PHP
Group:          Development/Languages
BuildRoot:      %{_tmppath}/%{name}-%{version}-%{release}-root
AutoReqProv:    no

%description
PHP 5.2.17-SecPatched (5.2.17+sec202612) for CentOS 5.11 (i386) built against
stock system OpenSSL 0.9.8e and Apache 2.2 with 12 CVE security backport
patches (01..12), matching the legacy archive CentOS 5 layout.
Excludes all /etc/* files so existing host configuration is never touched on
`rpm -Uvh`.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/usr/local %{buildroot}/usr/lib/httpd/modules \
         %{buildroot}/usr/share/doc/local-php/patches
cp -a /usr/local/php %{buildroot}/usr/local/
# Remove PEAR CLI wrappers owned by local-pear-1.0-1 so both packages install cleanly with zero overlap
rm -f %{buildroot}/usr/local/php/bin/pear \
      %{buildroot}/usr/local/php/bin/peardev \
      %{buildroot}/usr/local/php/bin/pecl \
      %{buildroot}/usr/local/php/bin/php_beautifier \
      %{buildroot}/usr/local/php/bin/gen_php_doc.sh \
      %{buildroot}/usr/local/php/lib/php/extensions/xdebug52.so
cp -a /usr/lib/httpd/modules/libphp5.so %{buildroot}/usr/lib/httpd/modules/
# Match 2017 checkinstall build: strip CLI binary only (keep libphp5.so and extensions/*.so unstripped)
strip %{buildroot}/usr/local/php/bin/php
cp -a /usr/local/src/CHANGELOG.md %{buildroot}/usr/share/doc/local-php/CHANGELOG.md
cp -a /usr/local/src/php-sec-patches/. %{buildroot}/usr/share/doc/local-php/patches/

%post
install -o apache -g apache -m 0770 -d /var/lib/php/session

%clean
rm -rf %{buildroot}

%files
%defattr(-,root,root,-)
/usr/local/php
/usr/lib/httpd/modules/libphp5.so
/usr/share/doc/local-php

%changelog
* Sun Dec 13 2026 SecPatched Maintainer <root@localhost> - 5.2.17-2.sec202612
- PHP 5.2.17-SecPatched (5.2.17+sec202612) for CentOS 5.11 i386
- Backport 12 security patches (CVE-2011-4885, CVE-2006-7243, CVE-2015-4024,
  CVE-2011-1938, CVE-2013-6420, CVE-2014-3597, CVE-2011-1148,
  CVE-2026-109618/109619, CVE-2016-7478/9137, CVE-2018-7584,
  CVE-2019-9638/9639/2018-14883, CVE-2019-6977)
- Build against stock system OpenSSL 0.9.8e (no custom PHP expired-cert patch,
  matching archive/centos5)
- Exclude all /etc/* files and PEAR CLI wrappers for clean drop-in rpm -Uvh
  upgrade over legacy local-php-5.2.17-1
- Strip /usr/local/php/bin/php only (matching 2017 legacy checkinstall build)
SPEC

# 3. local-pear-1.0-1 (noarch — PEAR DB-1.7.14, Var_Dump, Log, PHP_Beautifier + pear CLI)
build_spec_noarch local-pear <<'SPEC'
%define debug_package %{nil}
%define __os_install_post %{nil}
%define _binaries_in_noarch_packages_terminate_build 0
Name:           local-pear
Version:        1.0
Release:        1
Summary:        PEAR (DB 1.7.14, Var_Dump, Log, PHP_Beautifier) for local-php 5.2.17
License:        PHP
Group:          Applications/File
BuildArch:      noarch
BuildRoot:      %{_tmppath}/%{name}-%{version}-%{release}-root
Requires:       local-php = 5.2.17
AutoReqProv:    no

%description
Offline-installed PEAR libraries under /usr/local/pear and PEAR CLI scripts
for local-php 5.2.17-SecPatched.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/usr/local %{buildroot}/usr/local/php/bin
cp -a /usr/local/pear %{buildroot}/usr/local/
for f in pear peardev pecl php_beautifier gen_php_doc.sh; do
  if [ -e "/usr/local/php/bin/$f" ]; then
    cp -a "/usr/local/php/bin/$f" %{buildroot}/usr/local/php/bin/
  fi
done
{
  echo "/usr/local/pear"
  for f in pear peardev pecl php_beautifier gen_php_doc.sh; do
    if [ -e "%{buildroot}/usr/local/php/bin/$f" ]; then
      echo "/usr/local/php/bin/$f"
    fi
  done
} > /tmp/local-pear.files

%clean
rm -rf %{buildroot}

%files -f /tmp/local-pear.files
%defattr(-,root,root,-)
SPEC

cp -a "$TOPDIR"/RPMS/*/*.rpm "$OUTDIR"/
cp -a /usr/local/php/lib/php/extensions/xdebug52.so "$OUTDIR"/xdebug52.so
ls -lh "$OUTDIR"
