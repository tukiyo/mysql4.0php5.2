# CentOS 5.11 (i386 / 32-bit) — Apache HTTP Server 2.2.34-SecPatched + PHP 5.2.17-SecPatched
#   Produces RPMs under /build (to be used alongside rpm.centos5-secpatched.i386/):
#     - opt-httpd22-2.2.34-1.sec202612.i386.rpm       (/opt/httpd22, bundled APR 1.5, static PCRE 8.45, stock OpenSSL 0.9.8e, CVE 01..12)
#     - local-php-httpd22-5.2.17-2.sec202612.i386.rpm (/usr/local/php/* + /opt/httpd22/modules/libphp5.so, non-ZTS)
#     - xdebug52-httpd22.so                           (standalone 32-bit non-ZTS Xdebug module)
#
# Prerequisite:
#   Bootstrap `centos511-i386:base` once via secpatched/centos5.i386/bootstrap-base.sh (on x86_64/QEMU host)
#
# Build from repository root:
#   docker build -f secpatched/centos5.i386-httpd22/Dockerfile \
#     -t tukiyo3/mysql4.0php5.2:centos5-i386-httpd22 .
ARG BASE_IMAGE=centos511-i386:base
FROM ${BASE_IMAGE}

SHELL ["/usr/bin/linux32", "/bin/bash", "-c"]

ENV TZ=Asia/Tokyo \
    LANG=C \
    LC_ALL=C \
    PATH="/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

#----------------
# 1. CentOS 5.11 (i386) Vault + EPEL 5 (i386) build dependencies
#----------------
RUN echo "i686-redhat-linux" > /etc/rpm/platform \
 && rm -f /var/lib/rpm/__db.* \
 && rpm --rebuilddb \
 && yum install -y \
      gcc gcc-c++ make automake autoconf libtool libtool-ltdl-devel bison flex \
      patch diffutils tar bzip2 gzip findutils rpm-build file shadow-utils which procps perl \
      expat-devel ncurses-devel zlib-devel libxml2-devel \
      libpng-devel libjpeg-devel freetype-devel \
      openssl openssl-devel \
      libmcrypt-devel mhash-devel \
 && yum clean all \
 && uname -m \
 && file /usr/bin/gcc

WORKDIR /usr/local/src

#----------------
# 2. Static PCRE 8.45 (replaces ancient PCRE 6.6; isolated static build for httpd 2.2)
#----------------
COPY files/pcre-8.45.tar.bz2 /usr/local/src/
RUN tar xjf pcre-8.45.tar.bz2 \
 && cd pcre-8.45 \
 && ./configure \
      --prefix=/opt/httpd22-pcre \
      --disable-cpp \
      --disable-shared --enable-static \
      --enable-utf --enable-unicode-properties \
      --with-pic \
 && make -j"$(grep -c ^processor /proc/cpuinfo)" -s \
 && make install

#----------------
# 3. Apache HTTP Server 2.2.34-SecPatched under /opt/httpd22 (i386)
#    - Uses --with-included-apr (isolated APR 1.5.2 + APR-util 1.5.4 under /opt/httpd22/lib via rpath;
#      zero conflict with CentOS 5 system apr 1.2.7 / httpd 2.2.3)
#    - Stock system OpenSSL 0.9.8e (--no-openssl: compatible with files.centos5/allow_expired_certificates/openssl-0.9.8e-40/)
#    - Post-EOL security backports 01..12 + 99 (-SecPatched)
#----------------
COPY files/httpd-2.2.34.tar.bz2 /usr/local/src/
COPY patches/httpd-2.2.34/ /usr/local/src/httpd22-patches/
RUN tar xjf httpd-2.2.34.tar.bz2 \
 && chmod +x /usr/local/src/httpd22-patches/apply.sh \
 && /usr/local/src/httpd22-patches/apply.sh --src /usr/local/src/httpd-2.2.34 --no-openssl \
 && cd /usr/local/src/httpd-2.2.34 \
 && CFLAGS="-O2 -I/opt/httpd22-pcre/include -DPCRE_STATIC" \
    LDFLAGS="-Wl,-rpath,/opt/httpd22/lib" \
    ./configure \
      --prefix=/opt/httpd22 \
      --with-included-apr \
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
 && make -j"$(grep -c ^processor /proc/cpuinfo)" -s \
 && make install \
 && sed -i '1s|^#!.*|#!/usr/bin/perl|' /opt/httpd22/bin/apxs \
 && test "$(/opt/httpd22/bin/apxs -q INCLUDEDIR)" = "/opt/httpd22/include" \
 && file /opt/httpd22/bin/httpd /opt/httpd22/modules/mod_ssl.so \
 && /opt/httpd22/bin/httpd -v \
 && ldd /opt/httpd22/bin/httpd /opt/httpd22/modules/mod_ssl.so | grep -E 'apr|ssl|crypto'

#----------------
# 4. MySQL 4.0.30 client headers/libs (i386, /opt/mysql)
#----------------
COPY files/mysql-4.0.30.tar.gz /usr/local/src/
COPY patches/mysql-4.0.30/mysql-4.0.30-y2106-uint32-timestamp.patch /usr/local/src/
RUN tar xzf mysql-4.0.30.tar.gz \
 && cd mysql-4.0.30 \
 && patch -p1 --fuzz=0 < /usr/local/src/mysql-4.0.30-y2106-uint32-timestamp.patch \
 && ./configure \
      --prefix=/opt/mysql \
      --with-charset=ujis \
      --with-extra-charsets=sjis \
      --with-server-suffix=-Y2106-local \
      --without-server \
      --quiet \
 && make -j"$(grep -c ^processor /proc/cpuinfo)" -s \
 && make install \
 && echo "/opt/mysql/lib/mysql" > /etc/ld.so.conf.d/opt-mysql4.conf \
 && ldconfig \
 && file /opt/mysql/lib/mysql/libmysqlclient.so

#----------------
# 5. PHP 5.2.17-SecPatched (i386, non-ZTS) + Apache 2.2 /opt/httpd22/modules/libphp5.so
#----------------
COPY files/php-5.2.17.tar.bz2 files/xdebug-2.2.7.tgz /usr/local/src/
COPY patches/php-5.2.17/security/ /usr/local/src/php-sec-patches/
COPY patches/CHANGELOG.md /usr/local/src/CHANGELOG.md
RUN tar jxf php-5.2.17.tar.bz2 \
 && cd php-5.2.17 \
 && for p in /usr/local/src/php-sec-patches/[0-9][0-9]-*.patch; do patch -p1 --fuzz=0 < "$p"; done \
 && LDFLAGS="-Wl,-rpath,/opt/httpd22/lib" \
    ./configure --quiet \
      --prefix=/usr/local/php \
      --with-apxs2=/opt/httpd22/bin/apxs \
      --with-pear=/usr/local/pear \
      --disable-cgi \
      --enable-zend-multibyte \
      --enable-mbstring \
      --with-mysql=shared,/opt/mysql \
      --with-pdo-mysql=shared,/opt/mysql \
      --with-openssl \
      --with-mhash=shared,/usr \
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
 && make -j"$(grep -c ^processor /proc/cpuinfo)" -s \
 && make install \
 && sed -i '/libphp5.so/d' /opt/httpd22/conf/httpd.conf \
 && file /usr/local/php/bin/php /opt/httpd22/modules/libphp5.so \
 && /usr/local/php/bin/php -v \
 && /usr/local/php/bin/php-config --extension-dir

# Xdebug 2.2.7 (i386, non-ZTS for httpd 2.2 prefork)
RUN tar xzf /usr/local/src/xdebug-2.2.7.tgz -C /usr/local/src \
 && cd /usr/local/src/xdebug-2.2.7 \
 && /usr/local/php/bin/phpize \
 && ./configure --enable-xdebug --with-php-config=/usr/local/php/bin/php-config \
 && make -j"$(grep -c ^processor /proc/cpuinfo)" -s \
 && cp modules/xdebug.so /usr/local/php/lib/php/extensions/xdebug52-httpd22.so

#----------------
# 6. Package RPMs into /build
#----------------
COPY secpatched/centos5.i386-httpd22/package-rpms.sh /usr/local/src/package-rpms.sh
RUN chmod +x /usr/local/src/package-rpms.sh && /usr/local/src/package-rpms.sh

WORKDIR /build
