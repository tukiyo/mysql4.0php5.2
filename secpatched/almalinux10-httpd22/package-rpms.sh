#!/bin/bash
set -euo pipefail

export QA_RPATHS=0x003F
RPMBUILD=/root/rpmbuild
OUT=/build
DIST="el10"
mkdir -p "$RPMBUILD"/{BUILD,RPMS,SOURCES,SPECS,SRPMS} "$OUT"

build_spec() {
  local spec="$1"
  rpmbuild -bb --define "_topdir $RPMBUILD" "$spec"
}

# 1. opt-httpd22-2.2.34-1.sec202612.el10
cat <<EOF > "$RPMBUILD/SPECS/opt-httpd22.spec"
%define debug_package %{nil}
%define _build_id_links none
%define __os_install_post %{nil}
Name: opt-httpd22
Version: 2.2.34
Release: 1.sec202612.${DIST}
Summary: Apache HTTP Server 2.2.34-SecPatched (OpenSSL 3.x + post-EOL CVE backports) under /opt/httpd22
License: ASL 2.0
AutoReqProv: no
Requires: glibc, apr, apr-util, expat, zlib, openssl-libs >= 1:3.0, shadow-utils

%description
Apache HTTP Server 2.2.34-SecPatched (2.2.34+sec202612) installed isolated under
/opt/httpd22 for AlmaLinux 10 (x86_64_v2 / x86_64).
- Statically linked against PCRE 8.45 (zero conflict with OS pcre2)
- OpenSSL 3.5.x compatible mod_ssl (TLS 1.0-1.2, compatible with opt-openssl-allow-expired)
- Backports 12 post-EOL security fixes (CVE-2017-9798, CVE-2017-15715, CVE-2017-15710,
  CVE-2018-1312, CVE-2019-0220, CVE-2019-10092, CVE-2021-39275, CVE-2022-22720,
  CVE-2022-31813, CVE-2023-25690, CVE-2020-1927, CVE-2019-10098, CVE-2024-38474,
  CVE-2024-38475, CVE-2024-38476, CVE-2024-39573, CVE-2025-49812)
- Does NOT conflict with OS httpd 2.4 packages.

%install
mkdir -p %{buildroot}/opt \
         %{buildroot}/usr/lib/systemd/system \
         %{buildroot}/usr/share/doc/opt-httpd22/patches/openssl \
         %{buildroot}/usr/share/doc/opt-httpd22/patches/security
cp -a /opt/httpd22 %{buildroot}/opt/
rm -f %{buildroot}/opt/httpd22/modules/libphp5.so
cp -a /usr/local/src/httpd22-patches/README.md %{buildroot}/usr/share/doc/opt-httpd22/README.patches.md
cp -a /usr/local/src/httpd22-patches/openssl/. %{buildroot}/usr/share/doc/opt-httpd22/patches/openssl/
cp -a /usr/local/src/httpd22-patches/security/. %{buildroot}/usr/share/doc/opt-httpd22/patches/security/

cat <<'UNIT' > %{buildroot}/usr/lib/systemd/system/opt-httpd22.service
[Unit]
Description=Apache HTTP Server 2.2.34-SecPatched (/opt/httpd22)
After=network.target remote-fs.target nss-lookup.target

[Service]
Type=forking
PIDFile=/opt/httpd22/logs/httpd.pid
ExecStart=/opt/httpd22/bin/httpd -k start
ExecReload=/opt/httpd22/bin/httpd -k graceful
ExecStop=/opt/httpd22/bin/httpd -k graceful-stop
PrivateTmp=true
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
UNIT

cat <<'DROPIN' > %{buildroot}/usr/share/doc/opt-httpd22/opt-httpd22-openssl-allow-expired.conf.example
# Copy to /etc/systemd/system/opt-httpd22.service.d/10-openssl-allow-expired.conf
# then run: systemctl daemon-reload && systemctl restart opt-httpd22
[Service]
Environment="LD_LIBRARY_PATH=/opt/openssl-allow-expired/lib64"
Environment="OPENSSL_CONF=/opt/openssl-allow-expired/openssl.cnf"
DROPIN

%pre
getent group apache >/dev/null || groupadd -r -g 48 apache 2>/dev/null || groupadd -r apache
getent passwd apache >/dev/null || useradd -r -g apache -d /opt/httpd22/htdocs -s /sbin/nologin apache 2>/dev/null || true

%files
/opt/httpd22
/usr/lib/systemd/system/opt-httpd22.service
/usr/share/doc/opt-httpd22

%changelog
* Tue Dec 15 2026 SecPatched Maintainer <root@localhost> - 2.2.34-1.sec202612.${DIST}
- Build Apache HTTP Server 2.2.34-SecPatched for AlmaLinux 10 (OpenSSL 3.5.x + static PCRE 8.45)
- Apply post-EOL CVE backports 01..12 (CVE-2017-9798 through CVE-2025-49812)
- Cap mod_ssl protocol negotiation at TLS 1.2 for full Apache 2.2 SSLRequire/renegotiation stability
- Bundle opt-httpd22.service systemd unit and opt-openssl-allow-expired drop-in example
EOF
build_spec "$RPMBUILD/SPECS/opt-httpd22.spec"

# 2. local-php-httpd22-5.2.17-2.sec202612.el10
#    Full local-php (non-ZTS, matching CentOS 5/6 no-debug-non-zts-20060613!) + /opt/httpd22/modules/libphp5.so
EXT_DIR="$(/usr/local/php/bin/php-config --extension-dir)"
sed -i "s|^extension_dir = .*|extension_dir = \"${EXT_DIR}\"|" /etc/php.d/custom.ini

cat <<EOF > "$RPMBUILD/SPECS/local-php-httpd22.spec"
%define debug_package %{nil}
%define _build_id_links none
%define __os_install_post %{nil}
Name: local-php-httpd22
Version: 5.2.17
Release: 2.sec202612.${DIST}
Summary: PHP 5.2.17-SecPatched (non-ZTS) + Apache 2.2 mod_php5 (/opt/httpd22/modules/libphp5.so) for AlmaLinux 10
License: PHP
Provides: local-php = 5.2.17-2.sec202612.${DIST}
Conflicts: local-php
AutoReqProv: no
Requires: opt-httpd22, openssl-libs >= 1:3.0, opt-mysql4, opt-libmcrypt, mhash, libxml2, libpng, libjpeg-turbo, freetype, libxcrypt, zlib

%description
PHP 5.2.17-SecPatched (5.2.17+sec202612) compiled against Apache 2.2 (opt-httpd22,
prefork MPM -> non-ZTS extension_dir no-debug-non-zts-20060613, matching CentOS 5/6).
Provides /opt/httpd22/modules/libphp5.so and /usr/local/php/* (zero /etc/* files;
sample configs under /usr/share/doc/local-php/etc-samples/).
Drop-in replacement for local-php when running opt-httpd22 instead of OS httpd 2.4;
coexists seamlessly with local-pear, opt-mysql4, opt-libmcrypt, and opt-openssl-allow-expired.

%install
mkdir -p %{buildroot}/usr/local \
         %{buildroot}/opt/httpd22/modules \
         %{buildroot}/usr/share/doc/local-php/patches \
         %{buildroot}/usr/share/doc/local-php/etc-samples/php.d
cp -a /usr/local/php %{buildroot}/usr/local/
rm -f %{buildroot}/usr/local/php/bin/pear \
      %{buildroot}/usr/local/php/bin/peardev \
      %{buildroot}/usr/local/php/bin/pecl \
      %{buildroot}/usr/local/php/bin/php_beautifier \
      %{buildroot}/usr/local/php/bin/gen_php_doc.sh \
      %{buildroot}/usr/local/php/lib/php/extensions/xdebug52-httpd22.so
cp -a /opt/httpd22/modules/libphp5.so %{buildroot}/opt/httpd22/modules/
strip %{buildroot}/usr/local/php/bin/php
cp -a /usr/local/src/CHANGELOG.md %{buildroot}/usr/share/doc/local-php/CHANGELOG.md
cp -a /usr/local/src/php-5.2.17-openssl3.patch %{buildroot}/usr/share/doc/local-php/patches/
cp -a /usr/local/src/php-sec-patches/. %{buildroot}/usr/share/doc/local-php/patches/
cp -a /etc/php.ini %{buildroot}/usr/share/doc/local-php/etc-samples/php.ini
cp -a /etc/php.d/. %{buildroot}/usr/share/doc/local-php/etc-samples/php.d/
cp -a /opt/httpd22/conf/extra/php52.conf.example %{buildroot}/usr/share/doc/local-php/etc-samples/httpd22-php52.conf

%post
install -o apache -g apache -m 0770 -d /var/lib/php/session

%files
/usr/local/php
/opt/httpd22/modules/libphp5.so
/usr/share/doc/local-php

%changelog
* Tue Dec 15 2026 SecPatched Maintainer <root@localhost> - 5.2.17-2.sec202612.${DIST}
- Build PHP 5.2.17-SecPatched (non-ZTS, no-debug-non-zts-20060613) for opt-httpd22 (Apache 2.2.34-SecPatched)
- Install /opt/httpd22/modules/libphp5.so (Provides: local-php = 5.2.17 for local-pear compatibility)
EOF
build_spec "$RPMBUILD/SPECS/local-php-httpd22.spec"

find "$RPMBUILD/RPMS" -name '*.rpm' -exec cp -a {} "$OUT/" \;
cp -a /usr/local/php/lib/php/extensions/xdebug52-httpd22.so "$OUT/"
ls -lh "$OUT/"
