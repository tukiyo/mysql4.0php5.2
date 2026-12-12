# AlmaLinux 10 Standard AppStream PHP 8.4 + MySQL 4.0 (mysql40.so) + PHP 5.2 Compat Kit
#
# Design constraints satisfied:
#   1. ZERO external repositories (NO Remi, NO EPEL needed). Uses ONLY AlmaLinux 10
#      standard AppStream php8.4-* packages (works on x86_64_v2, x86-64-v3, aarch64).
#   2. ZERO patches to PHP 8.4 binary or source.
#   3. MySQL 4.0.30 libmysqlclient.a built with -fPIC, --without-openssl,
#      -O1 -fwrapv -fno-strict-aliasing, statically linked & symbol-isolated inside
#      mysql40.so (-Bsymbolic, --exclude-libs,ALL, version-script).
#   4. Includes /usr/local/sbin/rebuild_mysql40.sh + /usr/src/php8.4-mysql40/ for
#      one-command phpize rebuild after `dnf upgrade php8.4-*`.
#
# Build from repository root:
#   docker build -f php84-almalinux10/Dockerfile -t tukiyo3/mysql4.0php8.4-appstream:almalinux10 .
ARG BASE_IMAGE=almalinux/10-base:latest
FROM ${BASE_IMAGE}

ENV TZ=Asia/Tokyo \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    QA_RPATHS=0x003F

#----------------
# 1. AlmaLinux 10 standard AppStream php8.4-* & build tools (NO Remi!)
#----------------
RUN dnf install -y --setopt=install_weak_deps=False \
      gcc gcc-c++ make autoconf automake libtool binutils patch tar gzip findutils which procps-ng \
      rpm-build redhat-rpm-config zlib-ng-compat-devel libxcrypt-devel ncurses-devel \
      php8.4-cli php8.4-common php8.4-devel php8.4-fpm php8.4-mbstring php8.4-gd php8.4-xml \
 && dnf clean all \
 && php -v \
 && php-config --extension-dir

ENV C14="gcc -std=gnu89 -fpermissive -fsigned-char -fcommon -Wno-implicit-function-declaration -Wno-implicit-int -Wno-incompatible-pointer-types -Wno-int-conversion -Wno-return-mismatch" \
    CXX14="g++ -std=gnu++98 -fpermissive -fsigned-char" \
    CFG_GUESS="/usr/share/automake-1.16/config.guess" \
    CFG_SUB="/usr/share/automake-1.16/config.sub"

WORKDIR /usr/local/src

#----------------
# 2. Build static -fPIC MySQL 4.0.30 libmysqlclient.a (--without-server --without-openssl)
#----------------
COPY files/mysql-4.0.30.tar.gz /usr/local/src/
RUN tar xzf mysql-4.0.30.tar.gz \
 && cd mysql-4.0.30 \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && CC="$C14" CXX="$CXX14" \
    CFLAGS="-O1 -fPIC -fwrapv -fno-strict-aliasing -fno-delete-null-pointer-checks -DHAVE_GETHOSTBYNAME_R_GLIBC2_STYLE=1 -Dpthread_mutexattr_setkind_np=pthread_mutexattr_settype" \
    CXXFLAGS="-O1 -fPIC -fwrapv -fno-strict-aliasing -fno-delete-null-pointer-checks" \
    ./configure \
      --prefix=/usr/src/php8.4-mysql40/mysql40-client \
      --without-server \
      --without-openssl \
      --disable-shared \
      --enable-static \
      --with-charset=ujis \
      --with-extra-charsets=sjis \
 && make -C include -j"$(nproc)" \
 && make -C libmysql link_sources \
 && make -C libmysql conf_to_src \
 && make -C libmysql ctype_extra_sources.c \
 && make -C libmysql -j"$(nproc)" \
 && make -C include install \
 && make -C libmysql install \
 && rm -f /usr/src/php8.4-mysql40/mysql40-client/lib/mysql/libmysqlclient.la \
 && rm -rf /usr/local/src/mysql-4.0.30 \
 && ls -lh /usr/src/php8.4-mysql40/mysql40-client/lib/mysql/libmysqlclient.a

#----------------
# 3. Install ext-mysql40 source, 40-mysql40.ini, rebuild_mysql40.sh & build mysql40.so
#----------------
COPY php84-almalinux10/ext-mysql40/ /usr/src/php8.4-mysql40/ext-mysql40/
COPY php84-almalinux10/scripts/rebuild_mysql40.sh /usr/local/sbin/rebuild_mysql40.sh
RUN chmod 0755 /usr/local/sbin/rebuild_mysql40.sh \
 && install -m 0644 /usr/src/php8.4-mysql40/ext-mysql40/40-mysql40.ini /etc/php.d/40-mysql40.ini \
 && /usr/local/sbin/rebuild_mysql40.sh

#----------------
# 4. Install PHP 5.2 -> PHP 8.4 compatibility kit & scanner
#----------------
COPY php84-almalinux10/compat/ /usr/share/php52-compat/
RUN install -m 0644 /usr/share/php52-compat/99-php52-compat.ini /etc/php.d/99-php52-compat.ini \
 && install -m 0755 /usr/share/php52-compat/scan_php52_compat.php /usr/local/bin/scan_php52_compat.php \
 && printf '<?php require_once "DB.php"; echo "PHP=" . PHP_VERSION . " PEAR_DB=" . DB::apiVersion() . " EREG=" . (function_exists("ereg")?"yes":"no") . " MYSQL=" . (function_exists("mysql_connect")?"yes":"no") . "\n"; ?>' > /tmp/smoke.php \
 && php /tmp/smoke.php \
 && rm -f /tmp/smoke.php

#----------------
# 5. Package RPMs + standalone mysql40.so into /build
#----------------
COPY php84-almalinux10/rpm/ /usr/local/src/rpm-specs/
RUN chmod 0755 /usr/local/src/rpm-specs/package-rpms.sh \
 && /usr/local/src/rpm-specs/package-rpms.sh
