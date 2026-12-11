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

# 2. opt-mysql4-4.0.30
cat <<'EOF' > "$RPMBUILD/SPECS/opt-mysql4.spec"
%define debug_package %{nil}
%define _build_id_links none
%undefine __brp_mangle_shebangs
Name: opt-mysql4
Version: 4.0.30
Release: 1.el10
Summary: MySQL 4.0.30 (ujis/sjis) for AlmaLinux 10
License: GPLv2
AutoReqProv: no
Requires: glibc, libstdc++, libgcc, ncurses-libs, zlib-ng-compat, libxcrypt

%description
MySQL 4.0.30 server and client installed under /opt/mysql40.

%install
mkdir -p %{buildroot}/opt %{buildroot}/etc/ld.so.conf.d
cp -a /opt/mysql40 %{buildroot}/opt/
echo "/opt/mysql40/lib/mysql" > %{buildroot}/etc/ld.so.conf.d/opt-mysql40.conf
cp -a /etc/my.cnf.example-40 %{buildroot}/etc/my.cnf.example-40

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
EOF
build_spec "$RPMBUILD/SPECS/opt-mysql4.spec"

# 3. opt-httpd-2.2.34 (--disable-ssl; Apache 2.4 mod_ssl handles HTTPS)
cat <<'EOF' > "$RPMBUILD/SPECS/opt-httpd.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: opt-httpd
Version: 2.2.34
Release: 1.el10
Summary: Apache HTTP Server 2.2.34 for AlmaLinux 10 (without mod_ssl)
License: ASL 2.0
AutoReqProv: no
Requires: glibc, zlib-ng-compat, libxcrypt, expat

%description
Apache HTTP Server 2.2.34 installed under /opt/apache22.

%install
mkdir -p %{buildroot}/opt
cp -a /opt/apache22 %{buildroot}/opt/

%files
/opt/apache22
EOF
build_spec "$RPMBUILD/SPECS/opt-httpd.spec"

# 4. local-flex-2.5.4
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

# 6. local-php-5.2.17 (linked purely to AlmaLinux 10 system OpenSSL 3.x + allow-expired + SHA-1 + TLS 1.0)
cat <<'EOF' > "$RPMBUILD/SPECS/local-php.spec"
%define debug_package %{nil}
%define _build_id_links none
Name: local-php
Version: 5.2.17
Release: 1.ossl3.allowexpired.el10
Summary: PHP 5.2.17 CLI, Apache 2.4 module, extensions and Xdebug 2.2.7 (system OpenSSL 3.x)
License: PHP
AutoReqProv: no
Requires: openssl-libs >= 1:3.0, opt-mysql4, opt-libmcrypt, httpd, libxml2, mhash, libpng, libjpeg-turbo, freetype, libxcrypt, zlib-ng-compat

%description
PHP 5.2.17 linked to AlmaLinux 10 system OpenSSL 3.x (libssl.so.3 / libcrypto.so.3),
with SHA-1 signature support, TLS 1.0 fixed (tls://) + TLS 1.0-1.3 (ssl://),
legacy provider (RC4/RC2/MD4), and expired certificate verification bypass.

%install
mkdir -p %{buildroot}/usr/local %{buildroot}/usr/lib64/httpd/modules \
         %{buildroot}/etc/httpd/conf.d %{buildroot}/etc/httpd/conf.modules.d \
         %{buildroot}/etc/php.d
cp -a /usr/local/php %{buildroot}/usr/local/
cp -a /usr/lib64/httpd/modules/libphp5.so %{buildroot}/usr/lib64/httpd/modules/
cp -a /etc/php.ini %{buildroot}/etc/php.ini
cp -a /etc/php.d/. %{buildroot}/etc/php.d/
cp -a /etc/php52-openssl3.cnf %{buildroot}/etc/php52-openssl3.cnf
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
EOF
build_spec "$RPMBUILD/SPECS/local-php.spec"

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
Requires: local-php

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
