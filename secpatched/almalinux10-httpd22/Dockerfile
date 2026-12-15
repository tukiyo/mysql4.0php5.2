ARG BASE_IMAGE=almalinux/10-base:latest
FROM ${BASE_IMAGE}

ENV TZ=Asia/Tokyo \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    QA_RPATHS=0x003F

# Base build toolchain + APR 1.7.5 + OpenSSL 3.5.10 + PHP 5.2 build deps (AlmaLinux 10 x86_64_v2)
RUN dnf install -y --setopt=install_weak_deps=False epel-release \
 && dnf install -y --setopt=install_weak_deps=False \
      gcc gcc-c++ make automake autoconf libtool bison flex patch diffutils \
      tar bzip2 gzip xz findutils rpm-build file shadow-utils which procps-ng \
      apr-devel apr-util-devel expat-devel zlib-devel \
      openssl openssl-devel \
      libxml2-devel libpng-devel libjpeg-turbo-devel freetype-devel \
      mhash-devel ncurses-devel libxcrypt-devel \
 && dnf clean all

ENV C14="gcc -std=gnu89 -fpermissive -fsigned-char -fcommon -Wno-implicit-function-declaration -Wno-implicit-int -Wno-incompatible-pointer-types -Wno-int-conversion -Wno-return-mismatch -Wno-deprecated-declarations" \
    CXX14="g++ -std=gnu++98 -fpermissive -fsigned-char" \
    CFG_GUESS="/usr/share/automake-1.16/config.guess" \
    CFG_SUB="/usr/share/automake-1.16/config.sub"

WORKDIR /usr/local/src

#----------------
# 1. Static PCRE 8.45 (AlmaLinux 10 ships pcre2 only; isolated static build for httpd 2.2)
#----------------
COPY files/pcre-8.45.tar.bz2 /usr/local/src/
RUN tar xjf pcre-8.45.tar.bz2 \
 && cd pcre-8.45 \
 && cp "$CFG_GUESS" "$CFG_SUB" . \
 && ./configure \
      --prefix=/opt/httpd22-pcre \
      --disable-shared --enable-static \
      --enable-utf --enable-unicode-properties \
      --with-pic \
 && make -j"$(nproc)" \
 && make install

#----------------
# 2. Apache HTTP Server 2.2.34-SecPatched under /opt/httpd22
#    - OpenSSL 3.5.x compatible mod_ssl (TLS 1.0–1.2, compatible with opt-openssl-allow-expired)
#    - Post-EOL security backports 01..12 + 99 (-SecPatched)
#    - prefork MPM (for mod_php5 / PHP 5.2) + all standard legacy Apache 2.2 modules
#----------------
COPY files/httpd-2.2.34.tar.bz2 /usr/local/src/
COPY patches/httpd-2.2.34/ /usr/local/src/httpd22-patches/
RUN tar xjf httpd-2.2.34.tar.bz2 \
 && chmod +x /usr/local/src/httpd22-patches/apply.sh \
 && /usr/local/src/httpd22-patches/apply.sh --src /usr/local/src/httpd-2.2.34 \
 && cd /usr/local/src/httpd-2.2.34 \
 && CC="$C14" \
    ./configure \
      --prefix=/opt/httpd22 \
      --with-apr=/usr/bin/apr-1-config \
      --with-apr-util=/usr/bin/apu-1-config \
      --with-pcre=/opt/httpd22-pcre/bin/pcre-config \
      --with-mpm=prefork \
      --enable-so \
      --enable-mods-shared=most \
      --enable-ssl=shared --with-ssl=/usr \
      --enable-proxy=shared \
      --enable-proxy-connect=shared \
      --enable-proxy-ftp=shared \
      --enable-proxy-http=shared \
      --enable-proxy-ajp=shared \
      --enable-proxy-balancer=shared \
      --enable-rewrite=shared \
      --enable-deflate=shared \
      --enable-headers=shared \
      --enable-expires=shared \
      --enable-auth-digest=shared \
      --enable-info=shared \
      --enable-status=shared \
      --enable-cgi=shared \
 && make -j"$(nproc)" \
 && make install \
 && /opt/httpd22/bin/httpd -v \
 && ldd /opt/httpd22/modules/mod_ssl.so | grep -E 'ssl|crypto' \
 && ! nm -u /opt/httpd22/modules/mod_ssl.so | grep -q 'CRYPTO_malloc_init'

#----------------
# 3. Minimal libmcrypt & MySQL 4.0.30 client headers/libs (to compile Apache 2.2 libphp5.so)
#----------------
COPY files/libmcrypt-2.5.8.tar.gz /usr/local/src/
COPY files/mysql-4.0.30.tar.gz /usr/local/src/
COPY patches/mysql-4.0.30/mysql-4.0.30-y2106-uint32-timestamp.patch /usr/local/src/
RUN tar xzf libmcrypt-2.5.8.tar.gz \
 && cd libmcrypt-2.5.8 \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && CC="$C14" CXX="$CXX14" ./configure --prefix=/opt/libmcrypt --disable-posix-threads \
 && make -j"$(nproc)" && make install \
 && ln -sfn /opt/libmcrypt/lib /opt/libmcrypt/lib64 \
 && echo "/opt/libmcrypt/lib" > /etc/ld.so.conf.d/opt-libmcrypt.conf \
 && cd /usr/local/src \
 && tar xzf mysql-4.0.30.tar.gz \
 && cd mysql-4.0.30 \
 && patch -p1 --fuzz=0 < /usr/local/src/mysql-4.0.30-y2106-uint32-timestamp.patch \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && CC="$C14" CXX="$CXX14" \
    CFLAGS="-O1 -fwrapv -fno-strict-aliasing -fno-delete-null-pointer-checks -DHAVE_GETHOSTBYNAME_R_GLIBC2_STYLE=1 -Dpthread_mutexattr_setkind_np=pthread_mutexattr_settype" \
    CXXFLAGS="-O1 -std=gnu++98 -fpermissive -fsigned-char -fwrapv -fno-strict-aliasing -fno-delete-null-pointer-checks -DHAVE_GETHOSTBYNAME_R_GLIBC2_STYLE=1 -Dpthread_mutexattr_setkind_np=pthread_mutexattr_settype" \
    ./configure --prefix=/opt/mysql40 --without-server --with-charset=ujis --with-extra-charsets=sjis \
 && (grep -q "^#define HAVE_GETHOSTBYNAME_R_GLIBC2_STYLE 1" config.h || echo "#define HAVE_GETHOSTBYNAME_R_GLIBC2_STYLE 1" >> config.h) \
 && make -j"$(nproc)" && make install \
 && echo "/opt/mysql40/lib/mysql" > /etc/ld.so.conf.d/opt-mysql40.conf \
 && ldconfig \
 && ln -sfn /opt/mysql40 /opt/mysql \
 && ln -sfn /opt/mysql/lib/mysql/libmysqlclient.so /opt/mysql/lib/mysql/libmysqlclient_r.so \
 && ln -sfn /opt/mysql/lib /opt/mysql/lib64

#----------------
# 4. Build PHP 5.2.17-SecPatched Apache 2.2 SAPI module (/opt/httpd22/modules/libphp5.so)
#    AND non-ZTS extensions (/usr/local/php/lib/php/extensions/no-debug-non-zts-20060613)
#    NOTE: Uses Apache 2.2 apxs (/opt/httpd22/bin/apxs, prefork -> non-ZTS, exact CentOS 5/6 layout!)
#----------------
RUN dnf install -y --setopt=install_weak_deps=False perl-interpreter \
 && dnf clean all \
 && sed -i '1s|^#!.*|#!/usr/bin/perl|' /opt/httpd22/bin/apxs \
 && test "$(/opt/httpd22/bin/apxs -q INCLUDEDIR)" = "/opt/httpd22/include"

COPY files/php-5.2.17.tar.bz2 /usr/local/src/
COPY patches/php-5.2.17/base/ /usr/local/src/php-patch/
COPY patches/php-5.2.17/openssl/php-5.2.17-openssl3.patch /usr/local/src/
COPY patches/php-5.2.17/security/ /usr/local/src/php-sec-patches/
COPY patches/CHANGELOG.md /usr/local/src/CHANGELOG.md
COPY files/xdebug-2.2.7.tgz /usr/local/src/
RUN tar jxf php-5.2.17.tar.bz2 \
 && cd php-5.2.17 \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && patch -p0 -b < /usr/local/src/php-patch/php-5.2.17.patch \
 && patch -p0 -b < /usr/local/src/php-patch/gmp.patch \
 && patch -p1 < /usr/local/src/php-5.2.17-openssl3.patch \
 && for p in /usr/local/src/php-sec-patches/[0-9][0-9]-*.patch; do patch -p1 --fuzz=0 < "$p"; done \
 && CC="$C14" \
    CXX="$CXX14" \
    CFLAGS="-O2 -DATTRIBUTE_UNUSED=" \
    ./configure \
      --prefix=/usr/local/php \
      --with-apxs2=/opt/httpd22/bin/apxs \
      --with-pear=/usr/local/pear \
      --disable-cgi \
      --enable-zend-multibyte \
      --enable-mbstring \
      --with-mysql=shared,/opt/mysql \
      --with-pdo-mysql=shared,/opt/mysql \
      --with-openssl=/usr \
      --with-mhash=shared,/usr \
      --with-mcrypt=shared,/opt/libmcrypt \
      --enable-sockets \
      --enable-pcntl \
      --enable-sigchild \
      --with-gd=shared \
      --with-jpeg-dir=/usr \
      --with-png-dir=/usr \
      --with-zlib \
      --with-zlib-dir=/usr \
      --with-ttf \
      --with-freetype-dir=/usr \
      --enable-gd-native-ttf \
      --enable-gd-jis-conv \
      --with-config-file-path=/etc/ \
      --with-config-file-scan-dir=/etc/php.d \
      --with-libdir=lib64 \
 && make -j"$(nproc)" \
 && make install \
 && sed -i '/libphp5.so/d' /opt/httpd22/conf/httpd.conf \
 && /usr/local/php/bin/php -v \
 && /usr/local/php/bin/php-config --extension-dir

# Xdebug 2.2.7 (non-ZTS for httpd 2.2 prefork)
RUN tar xzf /usr/local/src/xdebug-2.2.7.tgz -C /usr/local/src \
 && cd /usr/local/src/xdebug-2.2.7 \
 && /usr/local/php/bin/phpize \
 && CC="$C14" ./configure --enable-xdebug --with-php-config=/usr/local/php/bin/php-config \
 && make -j"$(nproc)" \
 && cp modules/xdebug.so /usr/local/php/lib/php/extensions/xdebug52-httpd22.so

#----------------
# 5. Package RPMs into /build
#----------------
COPY etc/php.ini /etc/php.ini
COPY etc/php.d/ /etc/php.d/
COPY etc/httpd/conf.d/php.conf /opt/httpd22/conf/extra/php52.conf.example
COPY secpatched/almalinux10-httpd22/package-rpms.sh /usr/local/src/package-rpms.sh
RUN chmod +x /usr/local/src/package-rpms.sh && /usr/local/src/package-rpms.sh

WORKDIR /build
