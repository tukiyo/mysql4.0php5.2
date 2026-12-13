#!/bin/bash
set -euo pipefail

export QA_RPATHS=0x003F
RPMBUILD=/root/rpmbuild
OUT=/build
DIST="amzn2027"
mkdir -p "$RPMBUILD"/{BUILD,RPMS,SOURCES,SPECS,SRPMS} "$OUT"

OSSL_VER="$(cat /opt/openssl-allow-expired/.version)"

build_spec() {
  local spec="$1"
  rpmbuild -bb --define "_topdir $RPMBUILD" "$spec"
}

# 0. opt-openssl-allow-expired (isolated OpenSSL 3.x under /opt/openssl-allow-expired)
cat <<EOF > "$RPMBUILD/SPECS/opt-openssl-allow-expired.spec"
%define debug_package %{nil}
%define _build_id_links none
%define __os_install_post %{nil}
Name: opt-openssl-allow-expired
Version: ${OSSL_VER}
Release: 1.${DIST}
Summary: Isolated OpenSSL 3.x allowing expired certificates under /opt/openssl-allow-expired
License: Apache-2.0
AutoReqProv: no
Requires: glibc, zlib-ng-compat

%description
Amazon Linux 2027 OpenSSL ${OSSL_VER} rebuilt with expired-certificate acceptance
(crypto/x509/x509_vfy.c) and installed isolated under /opt/openssl-allow-expired.
Does NOT register in /etc/ld.so.conf.d/ and never replaces OS openssl-libs.
On Amazon Linux 2027, switch /etc/httpd/conf.modules.d/00-ssl.conf to load
the official OpenSSL-linked mod_ssl-ossl.so and activate selectively for Apache
httpd via systemd drop-in setting LD_LIBRARY_PATH=/opt/openssl-allow-expired/lib64
and OPENSSL_CONF=/opt/openssl-allow-expired/openssl.cnf.

%install
mkdir -p %{buildroot}/opt %{buildroot}/usr/share/doc/opt-openssl-allow-expired
cp -a /opt/openssl-allow-expired %{buildroot}/opt/
rm -f %{buildroot}/opt/openssl-allow-expired/.version
cp -a /usr/local/src/openssl-3.5-allow-expired-certificates.patch %{buildroot}/usr/share/doc/opt-openssl-allow-expired/
cat <<'DROPIN' > %{buildroot}/usr/share/doc/opt-openssl-allow-expired/httpd-openssl-allow-expired.conf.example
# On Amazon Linux 2027, also switch /etc/httpd/conf.modules.d/00-ssl.conf to load
# modules/mod_ssl-ossl.so (instead of modules/mod_ssl-awslc.so).
# Copy this file to /etc/systemd/system/httpd.service.d/10-openssl-allow-expired.conf
# then run: systemctl daemon-reload && systemctl restart httpd
[Service]
Environment="LD_LIBRARY_PATH=/opt/openssl-allow-expired/lib64"
Environment="OPENSSL_CONF=/opt/openssl-allow-expired/openssl.cnf"
DROPIN

%files
/opt/openssl-allow-expired
/usr/share/doc/opt-openssl-allow-expired

%changelog
* Sun Dec 13 2026 SecPatched Maintainer <root@localhost> - ${OSSL_VER}-1.${DIST}
- Initial isolated build of Amazon Linux 2027 OpenSSL ${OSSL_VER} under /opt/openssl-allow-expired
- Patch crypto/x509/x509_vfy.c (ossl_x509_check_cert_time) to allow expired certificates
- Bundle /opt/openssl-allow-expired/openssl.cnf (legacy + rh-allow-sha1-signatures + TLSv1 + SECLEVEL=0)
- Works with Amazon Linux 2027 official mod_ssl-ossl.so via httpd systemd drop-in
EOF
build_spec "$RPMBUILD/SPECS/opt-openssl-allow-expired.spec"

# 1. opt-libmcrypt-2.5.8
cat <<EOF > "$RPMBUILD/SPECS/opt-libmcrypt.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: opt-libmcrypt
Version: 2.5.8
Release: 1.${DIST}
Summary: libmcrypt 2.5.8 built from source for Amazon Linux 2027
License: LGPLv2+
AutoReqProv: no
Requires: glibc

%description
libmcrypt 2.5.8 installed under /opt/libmcrypt.

%install
mkdir -p %{buildroot}/opt %{buildroot}/etc/ld.so.conf.d
cp -a /opt/libmcrypt %{buildroot}/opt/
echo "/opt/libmcrypt/lib" > %{buildroot}/etc/ld.so.conf.d/opt-libmcrypt.conf

%post
/sbin/ldconfig

%postun
/sbin/ldconfig

%files
/opt/libmcrypt
/etc/ld.so.conf.d/opt-libmcrypt.conf
EOF
build_spec "$RPMBUILD/SPECS/opt-libmcrypt.spec"

# 2. opt-mhash-0.9.9.9
cat <<EOF > "$RPMBUILD/SPECS/opt-mhash.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: opt-mhash
Version: 0.9.9.9
Release: 1.${DIST}
Summary: mhash 0.9.9.9 built from source for Amazon Linux 2027
License: LGPLv2+
AutoReqProv: no
Requires: glibc

%description
mhash 0.9.9.9 installed under /opt/mhash.

%install
mkdir -p %{buildroot}/opt %{buildroot}/etc/ld.so.conf.d
cp -a /opt/mhash %{buildroot}/opt/
echo "/opt/mhash/lib" > %{buildroot}/etc/ld.so.conf.d/opt-mhash.conf

%post
/sbin/ldconfig

%postun
/sbin/ldconfig

%files
/opt/mhash
/etc/ld.so.conf.d/opt-mhash.conf
EOF
build_spec "$RPMBUILD/SPECS/opt-mhash.spec"

# 3. opt-mysql4-4.0.30 (Y2106 uint32 TIMESTAMP)
cat <<EOF > "$RPMBUILD/SPECS/opt-mysql4.spec"
%define debug_package %{nil}
%define _build_id_links none
%undefine __brp_mangle_shebangs
Name: opt-mysql4
Version: 4.0.30
Release: Y2106.local.${DIST}
Summary: MySQL 4.0.30-Y2106-local (ujis/sjis, Y2106 uint32 TIMESTAMP) for Amazon Linux 2027
License: GPLv2
AutoReqProv: no
Requires: glibc, libstdc++, libgcc, ncurses-libs, zlib-ng-compat, libxcrypt, shadow-utils

%description
MySQL 4.0.30-Y2106-local server and client installed under /opt/mysql40,
patched to extend 4-byte TIMESTAMP / UNIX_TIMESTAMP() / FROM_UNIXTIME()
to unsigned 32-bit range (up to 2106-02-07 06:28:15 UTC).

%install
mkdir -p %{buildroot}/opt %{buildroot}/etc/ld.so.conf.d %{buildroot}/usr/share/doc/opt-mysql4
cp -a /opt/mysql40 %{buildroot}/opt/
echo "/opt/mysql40/lib/mysql" > %{buildroot}/etc/ld.so.conf.d/opt-mysql40.conf
cp -a /etc/my.cnf.example-40 %{buildroot}/etc/my.cnf.example-40
cp -a /usr/local/src/mysql-4.0.30-y2106-uint32-timestamp.patch %{buildroot}/usr/share/doc/opt-mysql4/

%pre
getent group mysql >/dev/null || groupadd -r mysql
getent passwd mysql >/dev/null || useradd -r -g mysql -d /var/lib/mysql -s /sbin/nologin mysql

%post
ln -sfn /opt/mysql40 /opt/mysql
/sbin/ldconfig

%postun
/sbin/ldconfig

%files
/opt/mysql40
/etc/ld.so.conf.d/opt-mysql40.conf
/etc/my.cnf.example-40
/usr/share/doc/opt-mysql4

%changelog
* Sat Dec 12 2026 Local Maintainer <root@localhost> - 4.0.30-Y2106.local.${DIST}
- Build MySQL 4.0.30-Y2106-local for Amazon Linux 2027 with mysql-4.0.30-y2106-uint32-timestamp.patch
EOF
build_spec "$RPMBUILD/SPECS/opt-mysql4.spec"

# 4. local-flex-2.5.4
cat <<EOF > "$RPMBUILD/SPECS/local-flex.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: local-flex
Version: 2.5.4
Release: 1.${DIST}
Summary: flex 2.5.4a for PHP 5.2 parser generation
License: BSD
AutoReqProv: no
Requires: glibc

%description
flex 2.5.4a installed under /opt/flex.

%install
mkdir -p %{buildroot}/opt
cp -a /opt/flex %{buildroot}/opt/

%files
/opt/flex
EOF
build_spec "$RPMBUILD/SPECS/local-flex.spec"

# 5. local-re2c-0.16
cat <<EOF > "$RPMBUILD/SPECS/local-re2c.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: local-re2c
Version: 0.16
Release: 1.${DIST}
Summary: re2c 0.16 for PHP 5.2 lexer generation
License: Public Domain
AutoReqProv: no
Requires: glibc, libstdc++, libgcc

%description
re2c 0.16 installed under /opt/re2c.

%install
mkdir -p %{buildroot}/opt
cp -a /opt/re2c %{buildroot}/opt/

%files
/opt/re2c
EOF
build_spec "$RPMBUILD/SPECS/local-re2c.spec"

# 6. local-php-5.2.17-2.sec202612.amzn2027 (local-php layout: zero /etc/*, PEAR split, bin/php stripped only, exif disabled)
cat <<EOF > "$RPMBUILD/SPECS/local-php.spec"
%define debug_package %{nil}
%define _build_id_links none
%define __os_install_post %{nil}
Name: local-php
Version: 5.2.17
Release: 2.sec202612.${DIST}
Summary: PHP 5.2.17-SecPatched (5.2.17+sec202612) with CVE 01..12 backports for Amazon Linux 2027
License: PHP
AutoReqProv: no
Requires: openssl-libs >= 1:3.0, opt-mysql4, opt-libmcrypt, opt-mhash, httpd, libxml2, libpng, libjpeg-turbo, freetype, libxcrypt, zlib-ng-compat

%description
PHP 5.2.17-SecPatched (5.2.17+sec202612) for Amazon Linux 2027 built against
system OpenSSL 3.x ABI (libssl.so.3 / libcrypto.so.3) and Apache 2.4 with 12 CVE
security backport patches (01..12), matching the CentOS 5/6/AlmaLinux 10 local-php layout.
Excludes all /etc/* files so existing host configuration is never touched on
rpm -Uvh (sample configs are bundled under /usr/share/doc/local-php/etc-samples/).
Expired-certificate support is handled at the OpenSSL layer via the optional
opt-openssl-allow-expired package.

%install
mkdir -p %{buildroot}/usr/local %{buildroot}/usr/lib64/httpd/modules \
         %{buildroot}/usr/share/doc/local-php/patches \
         %{buildroot}/usr/share/doc/local-php/etc-samples/php.d \
         %{buildroot}/usr/share/doc/local-php/etc-samples/httpd/conf.d \
         %{buildroot}/usr/share/doc/local-php/etc-samples/httpd/conf.modules.d
cp -a /usr/local/php %{buildroot}/usr/local/
rm -f %{buildroot}/usr/local/php/bin/pear \
      %{buildroot}/usr/local/php/bin/peardev \
      %{buildroot}/usr/local/php/bin/pecl \
      %{buildroot}/usr/local/php/bin/php_beautifier \
      %{buildroot}/usr/local/php/bin/gen_php_doc.sh \
      %{buildroot}/usr/local/php/lib/php/extensions/xdebug52.so
cp -a /usr/lib64/httpd/modules/libphp5.so %{buildroot}/usr/lib64/httpd/modules/
strip %{buildroot}/usr/local/php/bin/php
cp -a /usr/local/src/CHANGELOG.md %{buildroot}/usr/share/doc/local-php/CHANGELOG.md
cp -a /usr/local/src/php-5.2.17-openssl3.patch %{buildroot}/usr/share/doc/local-php/patches/
cp -a /usr/local/src/php-sec-patches/. %{buildroot}/usr/share/doc/local-php/patches/
cp -a /etc/php.ini %{buildroot}/usr/share/doc/local-php/etc-samples/php.ini
cp -a /etc/php.d/. %{buildroot}/usr/share/doc/local-php/etc-samples/php.d/
cp -a /etc/httpd/conf.d/php.conf %{buildroot}/usr/share/doc/local-php/etc-samples/httpd/conf.d/php.conf
cp -a /etc/httpd/conf.modules.d/10-php52.conf %{buildroot}/usr/share/doc/local-php/etc-samples/httpd/conf.modules.d/10-php52.conf

%post
install -o apache -g apache -m 0770 -d /var/lib/php/session

%files
/usr/local/php
/usr/lib64/httpd/modules/libphp5.so
/usr/share/doc/local-php

%changelog
* Sun Dec 13 2026 SecPatched Maintainer <root@localhost> - 5.2.17-2.sec202612.${DIST}
- Convert package format from alt-php52 to CentOS 5/6/AlmaLinux 10 local-php layout
- Remove PHP-side expired-certificate patch (delegated to opt-openssl-allow-expired)
- Disable ext/exif by default (matching 2021 legacy builds; CVE-2019-9638 patch retained in source)
- Exclude all /etc/* files and PEAR CLI wrappers for safe rpm -Uvh (bundle samples in /usr/share/doc/local-php/etc-samples/)
- Strip /usr/local/php/bin/php only (keep libphp5.so and extensions/*.so unstripped)
EOF
build_spec "$RPMBUILD/SPECS/local-php.spec"

# 7. local-pear-1.0
cat <<EOF > "$RPMBUILD/SPECS/local-pear.spec"
%define debug_package %{nil}
%define _build_id_links none
%define __os_install_post %{nil}
%define _binaries_in_noarch_packages_terminate_build 0
Name: local-pear
Version: 1.0
Release: 1.${DIST}
Summary: PEAR packages (DB-1.7.14, Var_Dump, Log, PHP_Beautifier) for local-php 5.2.17
License: PHP
BuildArch: noarch
AutoReqProv: no
Requires: local-php = 5.2.17

%description
Offline-installed PEAR libraries under /usr/local/pear and PEAR CLI scripts
for local-php 5.2.17-SecPatched.

%install
mkdir -p %{buildroot}/usr/local %{buildroot}/usr/local/php/bin
cp -a /usr/local/pear %{buildroot}/usr/local/
for f in pear peardev pecl php_beautifier gen_php_doc.sh; do
  if [ -e "/usr/local/php/bin/\$f" ]; then
    cp -a "/usr/local/php/bin/\$f" %{buildroot}/usr/local/php/bin/
  fi
done
{
  echo "/usr/local/pear"
  for f in pear peardev pecl php_beautifier gen_php_doc.sh; do
    if [ -e "%{buildroot}/usr/local/php/bin/\$f" ]; then
      echo "/usr/local/php/bin/\$f"
    fi
  done
} > /tmp/local-pear.files

%files -f /tmp/local-pear.files
EOF
build_spec "$RPMBUILD/SPECS/local-pear.spec"

# 8. opt-ruby18-1.8.7
cat <<EOF > "$RPMBUILD/SPECS/opt-ruby18.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: opt-ruby18
Version: 1.8.7p374
Release: 1.${DIST}
Summary: Ruby 1.8.7-p374 built for Amazon Linux 2027 (without ext/openssl)
License: Ruby
AutoReqProv: no
Requires: glibc, zlib-ng-compat, libxcrypt

%description
Ruby 1.8.7-p374 installed under /opt/ruby18 (base runtime, without ext/openssl).

%install
mkdir -p %{buildroot}/opt
cp -a /opt/ruby18-base %{buildroot}/opt/ruby18

%files
/opt/ruby18
EOF
build_spec "$RPMBUILD/SPECS/opt-ruby18.spec"

# 9. mysql-ruby-2.8.2
cat <<EOF > "$RPMBUILD/SPECS/mysql-ruby.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: mysql-ruby
Version: 2.8.2
Release: 1.${DIST}
Summary: MySQL/Ruby 2.8.2 for opt-ruby18 and opt-mysql4
License: Ruby
AutoReqProv: no
Requires: opt-ruby18, opt-mysql4

%description
mysql.so extension for Ruby 1.8.7 linked against MySQL 4.0.30.

%install
mkdir -p %{buildroot}
cp -a /opt/pkg-mysql-ruby/. %{buildroot}/

%files
/opt/ruby18
EOF
build_spec "$RPMBUILD/SPECS/mysql-ruby.spec"

# 10. ruby-dbi-0.1.1
cat <<EOF > "$RPMBUILD/SPECS/ruby-dbi.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: ruby-dbi
Version: 0.1.1
Release: 1.${DIST}
Summary: Ruby/DBI 0.1.1 (dbi + dbd_mysql) for opt-ruby18
License: BSD
BuildArch: noarch
AutoReqProv: no
Requires: opt-ruby18, mysql-ruby

%description
Ruby/DBI 0.1.1 installed into /opt/ruby18.

%install
mkdir -p %{buildroot}
cp -a /opt/pkg-ruby-dbi/. %{buildroot}/

%files
/opt/ruby18
EOF
build_spec "$RPMBUILD/SPECS/ruby-dbi.spec"

find "$RPMBUILD/RPMS" -name '*.rpm' -exec cp -a {} "$OUT/" \;
cp -a /usr/local/php/lib/php/extensions/xdebug52.so "$OUT/"
ls -lh "$OUT/"
