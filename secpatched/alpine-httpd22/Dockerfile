# Alpine Linux 3.25 (x86_64, musl) — Apache HTTP Server 2.2.34-SecPatched + PHP 5.2.17-SecPatched
#   Produces APKs under /build (to be used alongside apk.alpine3.25.x86_64/):
#     - opt-httpd22-2.2.34-r1.apk       (/opt/httpd22, OpenSSL 3.5.x, static PCRE 8.45, CVE 01..12)
#     - local-php-httpd22-5.2.17-r2.apk (/usr/local/php/* + /opt/httpd22/modules/libphp5.so, non-ZTS)
#     - xdebug52-httpd22.so             (standalone non-ZTS Xdebug module)
#
# Build from repository root:
#   docker build --platform linux/amd64 -f secpatched/alpine-httpd22/Dockerfile \
#     -t tukiyo3/mysql4.0php5.2:alpine3.25-httpd22-x86_64 .
ARG BASE_IMAGE=alpine:3.25
FROM ${BASE_IMAGE}

RUN apk add --no-cache \
    bash build-base gcc g++ make patch diffutils file tar gzip bzip2 xz findutils coreutils \
    automake autoconf libtool abuild curl perl linux-headers \
    apr-dev apr-util-dev expat-dev zlib-dev \
    openssl openssl-dev \
    ncurses-dev libxml2-dev libjpeg-turbo-dev libpng-dev freetype-dev \
    libmcrypt-dev bison flex

ENV CFG_GUESS="/usr/share/abuild/config.guess" \
    CFG_SUB="/usr/share/abuild/config.sub" \
    C15="gcc -std=gnu89 -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -fpermissive -fsigned-char -fcommon -Wno-implicit-function-declaration -Wno-implicit-int -Wno-incompatible-pointer-types -Wno-int-conversion -Wno-return-mismatch -Wno-deprecated-declarations" \
    CXX15="g++ -std=gnu++98 -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -fpermissive -fsigned-char"

WORKDIR /usr/local/src

#----------------
# 1. Static PCRE 8.45 (Alpine 3.25 ships pcre2 only; isolated static build for httpd 2.2)
#----------------
COPY files/pcre-8.45.tar.bz2 /usr/local/src/
RUN tar xjf pcre-8.45.tar.bz2 \
 && cd pcre-8.45 \
 && cp "$CFG_GUESS" "$CFG_SUB" . \
 && CC="$C15" ./configure \
      --prefix=/opt/httpd22-pcre \
      --disable-cpp \
      --disable-shared --enable-static \
      --enable-utf --enable-unicode-properties \
      --with-pic \
 && make -j"$(nproc)" \
 && make install

#----------------
# 2. Apache HTTP Server 2.2.34-SecPatched under /opt/httpd22 (musl + OpenSSL 3.5.x + CVE 01..12)
#----------------
COPY files/httpd-2.2.34.tar.bz2 /usr/local/src/
COPY patches/httpd-2.2.34/ /usr/local/src/httpd22-patches/
RUN tar xjf httpd-2.2.34.tar.bz2 \
 && chmod +x /usr/local/src/httpd22-patches/apply.sh \
 && /usr/local/src/httpd22-patches/apply.sh --src /usr/local/src/httpd-2.2.34 \
 && cd /usr/local/src/httpd-2.2.34 \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && CC="$C15" \
    CFLAGS="-O2 -D_GNU_SOURCE -I/opt/httpd22-pcre/include -DPCRE_STATIC" \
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
 && sed -i '1s|^#!.*|#!/usr/bin/perl|' /opt/httpd22/bin/apxs \
 && test "$(/opt/httpd22/bin/apxs -q INCLUDEDIR)" = "/opt/httpd22/include" \
 && /opt/httpd22/bin/httpd -v \
 && ldd /opt/httpd22/modules/mod_ssl.so | grep -E 'ssl|crypto' \
 && ! nm -u /opt/httpd22/modules/mod_ssl.so | grep -q 'CRYPTO_malloc_init'

#----------------
# 3. Minimal mhash 0.9.9.9 & MySQL 4.0.30 client headers/libs (matching apk.alpine3.25.x86_64)
#----------------
COPY files/mhash-0.9.9.9.tar.bz2 files/mysql-4.0.30.tar.gz /usr/local/src/
COPY patches/mysql-4.0.30/mysql-4.0.30-y2106-uint32-timestamp.patch /usr/local/src/
RUN tar xjf mhash-0.9.9.9.tar.bz2 \
 && cd mhash-0.9.9.9 \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && CC="$C15" ac_cv_func_malloc_0_nonnull=yes ./configure --prefix=/opt/mhash \
 && make -j"$(nproc)" && make install \
 && cd /usr/local/src \
 && tar xzf mysql-4.0.30.tar.gz \
 && cd mysql-4.0.30 \
 && patch -p1 --fuzz=0 < /usr/local/src/mysql-4.0.30-y2106-uint32-timestamp.patch \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && sed -i 's/getconf GNU_LIBPTHREAD_VERSION/echo NPTL/' configure \
 && CC="$C15" CXX="$CXX15" \
    CFLAGS="-O1 -D_GNU_SOURCE -fwrapv -fno-strict-aliasing -fno-delete-null-pointer-checks -fno-builtin-stpcpy -fno-tree-loop-distribute-patterns -DHAVE_GETHOSTBYNAME_R_GLIBC2_STYLE=1 -Dpthread_mutexattr_setkind_np=pthread_mutexattr_settype" \
    CXXFLAGS="-O1 -D_GNU_SOURCE -std=gnu++98 -fpermissive -fsigned-char -fwrapv -fno-strict-aliasing -fno-delete-null-pointer-checks -fno-builtin-stpcpy -fno-tree-loop-distribute-patterns -DHAVE_GETHOSTBYNAME_R_GLIBC2_STYLE=1 -Dpthread_mutexattr_setkind_np=pthread_mutexattr_settype" \
    LDFLAGS="-Wl,-rpath,/opt/mysql40/lib/mysql" \
    ./configure --prefix=/opt/mysql40 --without-server --with-charset=ujis --with-extra-charsets=sjis \
 && (grep -q "^#define HAVE_GETHOSTBYNAME_R_GLIBC2_STYLE 1" config.h || echo "#define HAVE_GETHOSTBYNAME_R_GLIBC2_STYLE 1" >> config.h) \
 && make -j"$(nproc)" && make install \
 && ln -sfn /opt/mysql40 /opt/mysql \
 && ln -sfn /opt/mysql/lib/mysql/libmysqlclient.so /opt/mysql/lib/mysql/libmysqlclient_r.so \
 && ln -sfn /opt/mysql/lib /opt/mysql/lib64

#----------------
# 4. PHP 5.2.17-SecPatched (non-ZTS) + Apache 2.2 /opt/httpd22/modules/libphp5.so
#----------------
COPY files/php-5.2.17.tar.bz2 files/xdebug-2.2.7.tgz /usr/local/src/
COPY patches/php-5.2.17/base/ /usr/local/src/php-patch/
COPY patches/php-5.2.17/openssl/php-5.2.17-openssl3.patch /usr/local/src/
COPY patches/php-5.2.17/security/ /usr/local/src/php-sec-patches/
COPY patches/CHANGELOG.md /usr/local/src/CHANGELOG.md
RUN tar jxf php-5.2.17.tar.bz2 \
 && cd php-5.2.17 \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && patch -p0 -b < /usr/local/src/php-patch/php-5.2.17.patch \
 && patch -p0 -b < /usr/local/src/php-patch/gmp.patch \
 && patch -p1 < /usr/local/src/php-5.2.17-openssl3.patch \
 && for p in /usr/local/src/php-sec-patches/[0-9][0-9]-*.patch; do patch -p1 --fuzz=0 < "$p"; done \
 && CC="$C15" \
    CXX="$CXX15" \
    CFLAGS="-O2 -D_GNU_SOURCE -DATTRIBUTE_UNUSED=" \
    LDFLAGS="-Wl,-rpath,/opt/mysql40/lib/mysql -Wl,-rpath,/opt/mhash/lib" \
    ac_cv_func_mysql_commit=no \
    ac_cv_func_mysql_stmt_prepare=no \
    ac_cv_func_mysql_next_result=no \
    ac_cv_func_mysql_sqlstate=no \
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
      --with-mhash=shared,/opt/mhash \
      --with-mcrypt=shared,/usr \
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
 && make -j"$(nproc)" \
 && make install \
 && sed -i '/libphp5.so/d' /opt/httpd22/conf/httpd.conf \
 && /usr/local/php/bin/php -v \
 && /usr/local/php/bin/php-config --extension-dir

# Xdebug 2.2.7 (non-ZTS for httpd 2.2 prefork)
RUN tar xzf /usr/local/src/xdebug-2.2.7.tgz -C /usr/local/src \
 && cd /usr/local/src/xdebug-2.2.7 \
 && /usr/local/php/bin/phpize \
 && CC="$C15" ./configure --enable-xdebug --with-php-config=/usr/local/php/bin/php-config \
 && make -j"$(nproc)" \
 && cp modules/xdebug.so /usr/local/php/lib/php/extensions/xdebug52-httpd22.so

#----------------
# 5. Package APKs into /build
#----------------
COPY etc/php.ini /etc/php.ini
COPY etc/php.d/ /etc/php.d/
COPY etc/httpd/conf.d/php.conf /opt/httpd22/conf/extra/php52.conf.example
COPY secpatched/alpine-httpd22/package-apks.sh /usr/local/src/package-apks.sh
RUN chmod +x /usr/local/src/package-apks.sh && /usr/local/src/package-apks.sh

WORKDIR /build
