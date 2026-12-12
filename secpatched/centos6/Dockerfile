# CentOS 6 (x86_64) — SecPatched Stack
#   - MySQL 4.0.30-Y2106-local (unsigned 32-bit TIMESTAMP up to 2106-02-07 06:28:15 UTC)
#   - PHP 5.2.17-SecPatched (5.2.17+sec202612) — alt-php52
#       * Security patches 01..12 + 99-secpatched-version
#       * System OpenSSL 1.0.1e + configurable [php52_compat] allow_expired_certs (default: no)
#       * Apache 2.2.15 startup log output; not exposed in phpinfo()
#       * Built-in --enable-exif, shared mysql/pdo_mysql/gd/mcrypt/mhash
#   - Xdebug 2.2.7, PEAR (offline), local-flex, local-re2c, mysql-ruby, ruby-dbi (native Ruby 1.8.7)
#
# Build from repository root:
#   docker build --platform linux/amd64 -f secpatched/centos6/Dockerfile \
#     -t tukiyo3/mysql4.0php5.2:centos6-secpatched .
ARG BASE_IMAGE=centos:6
FROM ${BASE_IMAGE}

ENV TZ=Asia/Tokyo \
    LANG=C \
    LC_ALL=C \
    QA_RPATHS=0x003F

#----------------
# 1. CentOS 6.10 Vault (archive.kernel.org / IIJ) + EPEL 6 Archive & build dependencies
#----------------
RUN sed -i \
      -e 's/^mirrorlist=/#mirrorlist=/g' \
      -e 's|^#baseurl=http://mirror.centos.org/centos/\$releasever|baseurl=https://archive.kernel.org/centos-vault/6.10|g' \
      /etc/yum.repos.d/CentOS-Base.repo \
 && printf '[epel]\nname=EPEL 6 Archive\nbaseurl=https://archives.fedoraproject.org/pub/archive/epel/6/x86_64/\nenabled=1\ngpgcheck=0\n' \
      > /etc/yum.repos.d/epel-archive.repo \
 && yum install -y \
      gcc gcc-c++ make automake autoconf libtool bison flex patch diffutils \
      tar bzip2 gzip xz findutils rpm-build file shadow-utils which procps \
      ncurses-devel zlib-devel libxml2-devel \
      libpng-devel libjpeg-turbo-devel freetype-devel \
      openssl openssl-devel \
      httpd httpd-devel mod_ssl \
      libmcrypt-devel mhash-devel \
      ruby ruby-devel ORBit2-devel \
 && yum clean all

WORKDIR /usr/local/src

#----------------
# 2. MySQL 4.0.30-Y2106-local (/opt/mysql, keeping CentOS 6 layout)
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
      --with-charset=ujis \
      --with-extra-charsets=sjis \
      --with-server-suffix=-Y2106-local \
      --quiet \
 && make -j"$(nproc)" -s \
 && make install \
 && ln -sfn /opt/mysql/lib /opt/mysql/lib64 \
 && ln -sfn /opt/mysql/lib/mysql/libmysqlclient.so /opt/mysql/lib/mysql/libmysqlclient_r.so \
 && echo "/opt/mysql/lib/mysql" > /etc/ld.so.conf.d/opt-mysql4.conf \
 && ldconfig \
 && /opt/mysql/libexec/mysqld --version

#----------------
# 3. flex 2.5.4a, re2c 0.16, lemon
#----------------
COPY files/flex-2.5.4a.tar.gz files/re2c-0.16.tar.gz files/lemon.c /usr/local/src/
RUN gcc -o /usr/local/bin/lemon lemon.c \
 && CFG_GUESS="$(ls /usr/share/automake-*/config.guess | head -n 1)" \
 && CFG_SUB="$(ls /usr/share/automake-*/config.sub | head -n 1)" \
 && tar xzf flex-2.5.4a.tar.gz \
 && (cd flex-2.5.4 && cp "$CFG_GUESS" "$CFG_SUB" . && ./configure --prefix=/opt/flex && make -j"$(nproc)" -s && make install) \
 && tar xzf re2c-0.16.tar.gz \
 && (cd re2c-0.16 && cp "$CFG_GUESS" "$CFG_SUB" . && ./configure --prefix=/opt/re2c && make -j"$(nproc)" -s && make install)

#----------------
# 4. PHP 5.2.17-SecPatched (CentOS 6 system OpenSSL 1.0.1e + configurable allow_expired_certs + CVE 01..12)
#----------------
COPY files/php-5.2.17.tar.bz2 /usr/local/src/
COPY patches/php-5.2.17/openssl/php-5.2.17-openssl10-allow-expired-certificates.patch /usr/local/src/
COPY patches/php-5.2.17/security/ /usr/local/src/php-sec-patches/
COPY patches/CHANGELOG.md /usr/local/src/CHANGELOG.md
COPY patches/openssl/php52-openssl10.cnf /etc/php52-openssl.cnf
RUN tar jxf php-5.2.17.tar.bz2 \
 && cd php-5.2.17 \
 && patch -p1 --fuzz=0 < /usr/local/src/php-5.2.17-openssl10-allow-expired-certificates.patch \
 && for p in /usr/local/src/php-sec-patches/[0-9][0-9]-*.patch; do patch -p1 --fuzz=0 < "$p"; done \
 && PATH="/opt/flex/bin:/opt/re2c/bin:$PATH" ./configure --quiet \
      --prefix=/usr/local/php \
      --with-apxs2=/usr/sbin/apxs \
      --with-pear=/usr/local/pear \
      --disable-cgi \
      --enable-zend-multibyte \
      --enable-mbstring \
      --enable-exif \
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
 && sed -i '/libphp5.so/d' /etc/httpd/conf/httpd.conf \
 && /usr/local/php/bin/php -v

#----------------
# 5. Xdebug 2.2.7 & PHP/Apache config & PEAR (offline)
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
 && make -j"$(nproc)" -s \
 && cp modules/xdebug.so /usr/local/php/lib/php/extensions/xdebug52.so \
 && install -o apache -g apache -m 0770 -d /var/lib/php/session \
 && /usr/local/php/bin/pear install --offline /usr/local/src/pear/DB-1.7.14.tgz \
 && /usr/local/php/bin/pear install --offline /usr/local/src/pear/Var_Dump-1.0.4.tgz \
 && /usr/local/php/bin/pear install --offline /usr/local/src/pear/Log-1.12.9.tgz \
 && /usr/local/php/bin/pear install --offline /usr/local/src/pear/PHP_Beautifier-0.1.15.tgz

#----------------
# 6. mysql-ruby 2.8.2 & ruby-dbi 0.1.1 (CentOS 6 native Ruby 1.8.7)
#----------------
COPY files/ruby/mysql-ruby-2.8.2.tar.gz files/ruby/rel-0-1-1.tar.gz /usr/local/src/
RUN cd /usr/local/src \
 && tar xzf mysql-ruby-2.8.2.tar.gz \
 && cd mysql-ruby-2.8.2 \
 && ruby extconf.rb --with-mysql-dir=/opt/mysql \
 && make -j"$(nproc)" -s \
 && make install \
 && cd /usr/local/src \
 && tar xzf rel-0-1-1.tar.gz \
 && cd ruby-dbi-rel-0-1-1 \
 && ruby setup.rb config --with=dbi,dbd_mysql \
 && ruby setup.rb setup \
 && ruby setup.rb install

#----------------
# 7. Package all RPMs into /build
#----------------
COPY secpatched/centos6/package-rpms.sh /usr/local/src/package-rpms.sh
RUN chmod +x /usr/local/src/package-rpms.sh && /usr/local/src/package-rpms.sh
