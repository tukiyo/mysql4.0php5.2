# CentOS 6 (x86_64) — Apache HTTP Server 2.2.34-SecPatched + PHP 5.2.17-SecPatched
#   Produces RPMs under /build (to be used alongside rpm.centos6-secpatched.x86_64/):
#     - opt-httpd22-2.2.34-1.sec202612.el6.x86_64.rpm       (/opt/httpd22, stock OpenSSL 1.0.1e, static PCRE 8.45, CVE 01..12)
#     - local-php-httpd22-5.2.17-2.sec202612.el6.x86_64.rpm (/usr/local/php/* + /opt/httpd22/modules/libphp5.so, non-ZTS)
#     - xdebug52-httpd22.so                                 (standalone non-ZTS Xdebug module)
#
# Build from repository root:
#   docker build --platform linux/amd64 -f secpatched/centos6-httpd22/Dockerfile \
#     -t tukiyo3/mysql4.0php5.2:centos6-httpd22-x86_64 .
ARG BASE_IMAGE=centos:6
FROM ${BASE_IMAGE}

ENV TZ=Asia/Tokyo \
    LANG=C \
    LC_ALL=C \
    QA_RPATHS=0x003F

#----------------
# 1. CentOS 6.10 Vault + EPEL 6 Archive & build dependencies
#----------------
RUN sed -i \
      -e 's/^mirrorlist=/#mirrorlist=/g' \
      -e 's|^#baseurl=http://mirror.centos.org/centos/\$releasever|baseurl=https://archive.kernel.org/centos-vault/6.10|g' \
      /etc/yum.repos.d/CentOS-Base.repo \
 && printf '[epel]\nname=EPEL 6 Archive\nbaseurl=https://archives.fedoraproject.org/pub/archive/epel/6/x86_64/\nenabled=1\ngpgcheck=0\n' \
      > /etc/yum.repos.d/epel-archive.repo \
 && yum install -y \
      gcc gcc-c++ make automake autoconf libtool bison flex patch diffutils \
      tar bzip2 gzip xz findutils rpm-build file shadow-utils which procps perl \
      apr-devel apr-util-devel expat-devel zlib-devel \
      openssl openssl-devel \
      ncurses-devel libxml2-devel \
      libpng-devel libjpeg-turbo-devel freetype-devel \
      libmcrypt-devel mhash-devel \
 && yum clean all

WORKDIR /usr/local/src

#----------------
# 2. Static PCRE 8.45 (replaces legacy PCRE 7.8; isolated static build for httpd 2.2)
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
 && make -j"$(nproc)" -s \
 && make install

#----------------
# 3. Apache HTTP Server 2.2.34-SecPatched under /opt/httpd22
#    - Stock system OpenSSL 1.0.1e (--no-openssl: compatible with files.centos6/allow_expired_certificates/openssl-1.0.1e-58/)
#    - Post-EOL security backports 01..12 + 99 (-SecPatched)
#----------------
COPY files/httpd-2.2.34.tar.bz2 /usr/local/src/
COPY patches/httpd-2.2.34/ /usr/local/src/httpd22-patches/
RUN tar xjf httpd-2.2.34.tar.bz2 \
 && chmod +x /usr/local/src/httpd22-patches/apply.sh \
 && /usr/local/src/httpd22-patches/apply.sh --src /usr/local/src/httpd-2.2.34 --no-openssl \
 && cd /usr/local/src/httpd-2.2.34 \
 && CFLAGS="-O2 -I/opt/httpd22-pcre/include -DPCRE_STATIC" \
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
 && make -j"$(nproc)" -s \
 && make install \
 && sed -i '1s|^#!.*|#!/usr/bin/perl|' /opt/httpd22/bin/apxs \
 && test "$(/opt/httpd22/bin/apxs -q INCLUDEDIR)" = "/opt/httpd22/include" \
 && /opt/httpd22/bin/httpd -v \
 && ldd /opt/httpd22/modules/mod_ssl.so | grep -E 'ssl|crypto'

#----------------
# 4. MySQL 4.0.30 client headers/libs (/opt/mysql, matching rpm.centos6-secpatched.x86_64)
#----------------
COPY files/mysql-4.0.30.tar.gz /usr/local/src/
COPY patches/mysql-4.0.30/mysql-4.0.30-y2106-uint32-timestamp.patch /usr/local/src/
RUN tar xzf mysql-4.0.30.tar.gz \
 && cd mysql-4.0.30 \
 && CFG_GUESS="$(ls /usr/share/automake-*/config.guess | head -n 1)" \
 && CFG_SUB="$(ls /usr/share/automake-*/config.sub | head -n 1)" \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && patch -p1 --fuzz=0 < /usr/local/src/mysql-4.0.30-y2106-uint32-timestamp.patch \
 && ./configure \
      --prefix=/opt/mysql \
      --without-server \
      --with-charset=ujis \
      --with-extra-charsets=sjis \
      --with-server-suffix=-Y2106-local \
      --quiet \
 && make -j"$(nproc)" -s \
 && make install \
 && ln -sfn /opt/mysql/lib /opt/mysql/lib64 \
 && ln -sfn /opt/mysql/lib/mysql/libmysqlclient.so /opt/mysql/lib/mysql/libmysqlclient_r.so \
 && echo "/opt/mysql/lib/mysql" > /etc/ld.so.conf.d/opt-mysql4.conf \
 && ldconfig

#----------------
# 5. PHP 5.2.17-SecPatched (non-ZTS) + Apache 2.2 /opt/httpd22/modules/libphp5.so
#----------------
COPY files/php-5.2.17.tar.bz2 files/xdebug-2.2.7.tgz /usr/local/src/
COPY patches/php-5.2.17/security/ /usr/local/src/php-sec-patches/
COPY patches/CHANGELOG.md /usr/local/src/CHANGELOG.md
RUN tar jxf php-5.2.17.tar.bz2 \
 && cd php-5.2.17 \
 && for p in /usr/local/src/php-sec-patches/[0-9][0-9]-*.patch; do patch -p1 --fuzz=0 < "$p"; done \
 && ./configure --quiet \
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
      --with-libdir=lib64 \
 && make -j"$(nproc)" -s \
 && make install \
 && sed -i '/libphp5.so/d' /opt/httpd22/conf/httpd.conf \
 && /usr/local/php/bin/php -v \
 && /usr/local/php/bin/php-config --extension-dir

# Xdebug 2.2.7 (non-ZTS for httpd 2.2 prefork)
RUN tar xzf /usr/local/src/xdebug-2.2.7.tgz -C /usr/local/src \
 && cd /usr/local/src/xdebug-2.2.7 \
 && /usr/local/php/bin/phpize \
 && ./configure --enable-xdebug --with-php-config=/usr/local/php/bin/php-config \
 && make -j"$(nproc)" -s \
 && cp modules/xdebug.so /usr/local/php/lib/php/extensions/xdebug52-httpd22.so

#----------------
# 6. Package RPMs into /build
#----------------
COPY secpatched/centos6-httpd22/package-rpms.sh /usr/local/src/package-rpms.sh
RUN chmod +x /usr/local/src/package-rpms.sh && /usr/local/src/package-rpms.sh

WORKDIR /build
