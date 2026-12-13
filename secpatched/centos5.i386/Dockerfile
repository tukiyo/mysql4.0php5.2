# CentOS 5.11 (i386 / 32-bit) — PHP 5.2.17-SecPatched Stack
#   Packages produced (split cleanly to match legacy CentOS 5.11 i386 layout):
#     - local-php-5.2.17-2.sec202612.i386.rpm (PHP 5.2.17-SecPatched (5.2.17+sec202612), CVE 01..12, stock OpenSSL 0.9.8e)
#     - local-re2c-0.16-1.i386.rpm    (/usr/local/bin/re2c)
#     - local-pear-1.0-1.noarch.rpm   (/usr/local/pear + pear/peardev CLI)
#     - xdebug52.so                   (standalone 32-bit module)
#
# Prerequisite:
#   Bootstrap `centos511-i386:base` once via secpatched/centos5.i386/bootstrap-base.sh
#
# Build from repository root:
#   docker build -f secpatched/centos5.i386/Dockerfile -t tukiyo3/mysql4.0php5.2:centos5-i386-secpatched .
ARG BASE_IMAGE=centos511-i386:base
FROM ${BASE_IMAGE}

# Force 32-bit i686/i386 personality in every RUN layer even on an x86_64 host kernel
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
      patch diffutils tar bzip2 gzip findutils rpm-build file shadow-utils which procps \
      ncurses-devel zlib-devel libxml2-devel \
      libpng-devel libjpeg-devel freetype-devel \
      openssl openssl-devel \
      httpd httpd-devel mod_ssl \
      libmcrypt-devel mhash-devel \
 && yum clean all \
 && uname -m \
 && file /usr/bin/gcc

WORKDIR /usr/local/src

#----------------
# 2. MySQL 4.0.30 (i386, /opt/mysql — client headers & libmysqlclient for PHP mysql/pdo_mysql)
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
# 3. re2c 0.16 (/usr/local) & lemon (/usr/local/bin/lemon)
#----------------
COPY files/re2c-0.16.tar.gz files/lemon.c /usr/local/src/
RUN gcc -o /usr/local/bin/lemon lemon.c \
 && tar xzf re2c-0.16.tar.gz \
 && cd re2c-0.16 \
 && ./configure --prefix=/usr/local \
 && make -j"$(grep -c ^processor /proc/cpuinfo)" -s \
 && make install \
 && file /usr/local/bin/re2c \
 && /usr/local/bin/re2c -v

#----------------
# 4. PHP 5.2.17-SecPatched (i386, CentOS 5 stock OpenSSL 0.9.8e + CVE 01..12 only, matching archive/centos5)
#----------------
COPY files/php-5.2.17.tar.bz2 /usr/local/src/
COPY patches/php-5.2.17/security/ /usr/local/src/php-sec-patches/
RUN tar jxf php-5.2.17.tar.bz2 \
 && cd php-5.2.17 \
 && for p in /usr/local/src/php-sec-patches/[0-9][0-9]-*.patch; do patch -p1 --fuzz=0 < "$p"; done \
 && ./configure --quiet \
      --prefix=/usr/local/php \
      --with-apxs2=/usr/sbin/apxs \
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
 && sed -i '/libphp5.so/d' /etc/httpd/conf/httpd.conf \
 && file /usr/local/php/bin/php /usr/lib/httpd/modules/libphp5.so \
 && /usr/local/php/bin/php -v

#----------------
# 5. Xdebug 2.2.7, PHP/Apache config & PEAR (offline)
#----------------
COPY files/xdebug-2.2.7.tgz /usr/local/src/
COPY files/pear/ /usr/local/src/pear/
COPY etc/php.ini /etc/php.ini
COPY etc/php.d/ /etc/php.d/
RUN EXT_DIR="$(/usr/local/php/bin/php-config --extension-dir)" \
 && sed -i "s|^extension_dir = .*|extension_dir = \"${EXT_DIR}\"|" /etc/php.d/custom.ini \
 && printf '<IfModule !mod_php5.c>\n    LoadModule php5_module modules/libphp5.so\n</IfModule>\n<IfModule mime_module>\n    AddType application/x-httpd-php .php\n</IfModule>\n' \
      > /etc/httpd/conf.d/php.conf \
 && tar xzf /usr/local/src/xdebug-2.2.7.tgz -C /usr/local/src \
 && cd /usr/local/src/xdebug-2.2.7 \
 && /usr/local/php/bin/phpize \
 && ./configure --enable-xdebug --with-php-config=/usr/local/php/bin/php-config \
 && make -j"$(grep -c ^processor /proc/cpuinfo)" -s \
 && cp modules/xdebug.so /usr/local/php/lib/php/extensions/xdebug52.so \
 && install -o apache -g apache -m 0770 -d /var/lib/php/session \
 && /usr/local/php/bin/pear install --offline /usr/local/src/pear/DB-1.7.14.tgz \
 && /usr/local/php/bin/pear install --offline /usr/local/src/pear/Var_Dump-1.0.4.tgz \
 && /usr/local/php/bin/pear install --offline /usr/local/src/pear/Log-1.12.9.tgz \
 && /usr/local/php/bin/pear install --offline /usr/local/src/pear/PHP_Beautifier-0.1.15.tgz

#----------------
# 6. Package local-php-5.2.17-2.sec202612, local-re2c-0.16-1, local-pear-1.0-1 into /build
#----------------
COPY patches/CHANGELOG.md /usr/local/src/CHANGELOG.md
COPY secpatched/centos5.i386/package-rpms.sh /usr/local/src/package-rpms.sh
RUN chmod +x /usr/local/src/package-rpms.sh && /usr/local/src/package-rpms.sh
