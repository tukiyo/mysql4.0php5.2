#!/bin/bash
set -euo pipefail

export QA_RPATHS=0x003F
RPMBUILD=/root/rpmbuild
OUT=/build
mkdir -p "$RPMBUILD"/{BUILD,RPMS,SOURCES,SPECS,SRPMS} "$OUT"

build_spec() {
  local spec="$1"
  rpmbuild -bb --define "_topdir $RPMBUILD" "$spec"
}

# 1. opt-libmcrypt-2.5.8 (dropped from EL10 / EPEL 10)
cat <<'EOF' > "$RPMBUILD/SPECS/opt-libmcrypt.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: opt-libmcrypt
Version: 2.5.8
Release: 1.el10
Summary: libmcrypt 2.5.8 built from source for AlmaLinux 10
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

# 2. opt-mysql4-4.0.30 (with Y2106 uint32 TIMESTAMP extension)
cat <<'EOF' > "$RPMBUILD/SPECS/opt-mysql4.spec"
%define debug_package %{nil}
%define _build_id_links none
%undefine __brp_mangle_shebangs
Name: opt-mysql4
Version: 4.0.30
Release: Y2106.local.el10
Summary: MySQL 4.0.30-Y2106-local (ujis/sjis, Y2106 uint32 TIMESTAMP) for AlmaLinux 10
License: GPLv2
AutoReqProv: no
Requires: glibc, libstdc++, libgcc, ncurses-libs, zlib-ng-compat, libxcrypt

%description
MySQL 4.0.30 server and client installed under /opt/mysql40,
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
* Sat Dec 12 2026 Local Maintainer <root@localhost> - 4.0.30-Y2106.local.el10
- Identify server runtime and package as mysql4.0.30-Y2106-local (--with-server-suffix=-Y2106-local)
- Apply mysql-4.0.30-y2106-uint32-timestamp.patch: extend TIMESTAMP, UNIX_TIMESTAMP(),
  FROM_UNIXTIME(), and DATE_FORMAT()/YEAR() on TIMESTAMP columns to full unsigned 32-bit
  range (1970-01-01 to 2106-02-07 06:28:15 UTC) while preserving 4-byte on-disk compatibility
- Fix 4-digit century rendering in Field_timestamp::val_int()/val_str() for years 2070-2106
- Bundle standalone patch under /usr/share/doc/opt-mysql4/

* Fri Dec 11 2026 Local Maintainer <root@localhost> - 4.0.30-1.el10
- Initial AlmaLinux 10 (x86_64_v2) build of MySQL 4.0.30 (ujis/sjis)
EOF
build_spec "$RPMBUILD/SPECS/opt-mysql4.spec"

# 3. local-flex-2.5.4
cat <<'EOF' > "$RPMBUILD/SPECS/local-flex.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: local-flex
Version: 2.5.4
Release: 1.el10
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
cat <<'EOF' > "$RPMBUILD/SPECS/local-re2c.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: local-re2c
Version: 0.16
Release: 1.el10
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

# 5. alt-php52-5.2.17 (PHP 5.2.17-SecPatched linked purely to AlmaLinux 10 system OpenSSL 3.x + allow-expired + SHA-1 + TLS 1.0 + CVE fixes)
cat <<'EOF' > "$RPMBUILD/SPECS/alt-php52.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: alt-php52
Version: 5.2.17
Release: SecPatched.local.ossl3.el10
Summary: PHP 5.2.17-SecPatched (Security Patched) CLI, Apache 2.4 module, extensions and Xdebug 2.2.7
License: PHP
AutoReqProv: no
Provides: alt-php = 5.2.17, local-php = 5.2.17
Obsoletes: local-php < 5.2.17-999
Requires: openssl-libs >= 1:3.0, opt-mysql4, opt-libmcrypt, httpd, libxml2, mhash, libpng, libjpeg-turbo, freetype, libxcrypt, zlib-ng-compat

%description
PHP 5.2.17-SecPatched (Security Patched) linked to AlmaLinux 10 system OpenSSL 3.x (libssl.so.3 / libcrypto.so.3),
with SHA-1 signature support, TLS 1.0 fixed (tls://) + TLS 1.0-1.3 (ssl://),
legacy provider (RC4/RC2/MD4), expired certificate verification bypass,
and security backports (CVE-2011-4885, CVE-2006-7243, CVE-2015-4024,
CVE-2011-1938, CVE-2013-6420, CVE-2014-3597, CVE-2011-1148,
CVE-2026-109618, CVE-2026-109619, CVE-2016-7478, CVE-2016-9137,
CVE-2018-7584, CVE-2019-9638, CVE-2019-9639, CVE-2018-14883, CVE-2019-6977).

%install
mkdir -p %{buildroot}/usr/local %{buildroot}/usr/lib64/httpd/modules \
         %{buildroot}/etc/httpd/conf.d %{buildroot}/etc/httpd/conf.modules.d \
         %{buildroot}/etc/php.d %{buildroot}/usr/share/doc/alt-php52/patches
cp -a /usr/local/php %{buildroot}/usr/local/
cp -a /usr/lib64/httpd/modules/libphp5.so %{buildroot}/usr/lib64/httpd/modules/
cp -a /etc/php.ini %{buildroot}/etc/php.ini
cp -a /etc/php.d/. %{buildroot}/etc/php.d/
cp -a /etc/php52-openssl3.cnf %{buildroot}/etc/php52-openssl3.cnf
cp -a /usr/local/src/CHANGELOG.md %{buildroot}/usr/share/doc/alt-php52/CHANGELOG.md
cp -a /usr/local/src/php-5.2.17-openssl3.patch %{buildroot}/usr/share/doc/alt-php52/patches/
cp -a /usr/local/src/php-5.2.17-openssl3-allow-expired-certificates.patch %{buildroot}/usr/share/doc/alt-php52/patches/
cp -a /usr/local/src/php-sec-patches/. %{buildroot}/usr/share/doc/alt-php52/patches/
echo "LoadModule php5_module modules/libphp5.so" > %{buildroot}/etc/httpd/conf.modules.d/10-php52.conf
cp -a /etc/httpd/conf.d/php.conf %{buildroot}/etc/httpd/conf.d/php.conf

%post
install -o apache -g apache -m 0770 -d /var/lib/php/session

%files
/usr/local/php
/usr/lib64/httpd/modules/libphp5.so
/etc/httpd/conf.modules.d/10-php52.conf
/etc/httpd/conf.d/php.conf
%config(noreplace) /etc/php.ini
%config(noreplace) /etc/php52-openssl3.cnf
/etc/php.d
/usr/share/doc/alt-php52

%changelog
* Sat Dec 12 2026 Local Maintainer <root@localhost> - 5.2.17-SecPatched.local.ossl3.el10
- Rename package from local-php to alt-php52 (Provides/Obsoletes local-php)
- Identify runtime and package as PHP 5.2.17-SecPatched (Security Patched, no date stamp) via 99-php-5.2.17-secpatched-version.patch
- Backport CVE-2026-109618 / CVE-2026-109619: harden OOM zend_bailout() and php_request_shutdown() against UAF, recursive OOM, and persistent worker state pollution
- Backport CVE-2016-7478 / CVE-2016-9137: fix unserialize() var_hash UAF, is_ref corruption, overwritten-slot re-reference, and __wakeup() ordering
- Backport CVE-2018-7584: prevent stack/heap buffer underflow in HTTP stream status and header line parsing
- Backport CVE-2019-9638 / CVE-2019-9639 / CVE-2018-14883: add integer-overflow and OOB-read bounds checks across ext/exif JPEG/TIFF/MakerNote parsing; enable exif extension
- Backport CVE-2019-6977: bounds-check palette pixel indices in gdImageColorMatch() (ext/gd/libgd/gd_topal.c)
- Backport CVE-2011-4885: add max_input_vars INI directive (default 1000) for GET/POST/COOKIE/multipart
- Backport CVE-2006-7243: reject NUL bytes in filesystem and include/require paths
- Backport CVE-2015-4024: prevent O(N^2) multipart header line-folding DoS in rfc1867.c
- Backport CVE-2011-1938: bounds-check AF_UNIX sun_path in socket_connect() and socket_bind()
- Backport CVE-2013-6420: strict ASN.1 timestamp validation in openssl_x509_parse()
- Backport CVE-2014-3597: packet end-pointer and TXT length checks in dns_get_record()
- Backport CVE-2011-1148: unconditional zval separation in substr_replace() to prevent UAF
- Bundle standalone patches and CHANGELOG.md under /usr/share/doc/alt-php52/
- Drop unused opt-httpd (Apache 2.2.34) package from AlmaLinux 10 stack

* Fri Dec 11 2026 Local Maintainer <root@localhost> - 5.2.17-1.ossl3.allowexpired.el10
- Initial AlmaLinux 10 (x86_64_v2) build linked against system OpenSSL 3.5.x
- Add OpenSSL 3.x compatibility, legacy provider, SHA-1, TLS 1.0 fixed (tls://), and allow-expired patches
EOF
build_spec "$RPMBUILD/SPECS/alt-php52.spec"

# 7. local-pear-1.0
cat <<'EOF' > "$RPMBUILD/SPECS/local-pear.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: local-pear
Version: 1.0
Release: 1.el10
Summary: PEAR packages (DB-1.7.14, Var_Dump, Log, PHP_Beautifier)
License: PHP
BuildArch: noarch
AutoReqProv: no
Requires: alt-php52

%description
PEAR libraries installed under /usr/local/pear.

%install
mkdir -p %{buildroot}/usr/local
cp -a /usr/local/pear %{buildroot}/usr/local/

%files
/usr/local/pear
EOF
build_spec "$RPMBUILD/SPECS/local-pear.spec"

# 8. opt-ruby18-1.8.7 (built without ext/openssl)
cat <<'EOF' > "$RPMBUILD/SPECS/opt-ruby18.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: opt-ruby18
Version: 1.8.7p374
Release: 1.el10
Summary: Ruby 1.8.7-p374 built for AlmaLinux 10 (without ext/openssl)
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
cat <<'EOF' > "$RPMBUILD/SPECS/mysql-ruby.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: mysql-ruby
Version: 2.8.2
Release: 1.el10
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
cat <<'EOF' > "$RPMBUILD/SPECS/ruby-dbi.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: ruby-dbi
Version: 0.1.1
Release: 1.el10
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
