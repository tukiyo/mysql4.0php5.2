ARG BASE_IMAGE=public.ecr.aws/amazonlinux/amazonlinux:2023
FROM ${BASE_IMAGE}

ENV TZ=Asia/Tokyo \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    QA_RPATHS=0x003F

# Base build toolchain & runtime dependencies (Amazon Linux 2023: dnf, GCC 11.5, OpenSSL 3.5.8)
RUN dnf install -y --setopt=install_weak_deps=False \
      gcc gcc-c++ make automake autoconf libtool bison flex patch diffutils \
      tar bzip2 gzip xz findutils rpm-build file shadow-utils which procps-ng \
      dnf-plugins-core git-core perl perl-core lksctp-tools-devel \
      ncurses-devel zlib-devel libxml2-devel libxcrypt-devel \
      libpng-devel libjpeg-turbo-devel freetype-devel \
      openssl openssl-devel \
      httpd httpd-devel mod_ssl \
 && dnf clean all

ENV C11="gcc -std=gnu89 -fpermissive -fsigned-char -fcommon -Wno-implicit-function-declaration -Wno-implicit-int -Wno-incompatible-pointer-types -Wno-int-conversion" \
    CXX11="g++ -std=gnu++98 -fpermissive -fsigned-char" \
    CFG_GUESS="/usr/share/automake-1.16/config.guess" \
    CFG_SUB="/usr/share/automake-1.16/config.sub"

WORKDIR /usr/local/src

#----------------
# 0. Isolated OpenSSL 3.x with allow-expired-certificates patch under /opt/openssl-allow-expired
#    Built from Amazon Linux 2023 official openssl SRPM so ABI/SONAME/rh-allow-sha1-signatures match OS mod_ssl.
#    NEVER registered in /etc/ld.so.conf.d/ (used only by httpd via systemd drop-in LD_LIBRARY_PATH).
#----------------
COPY patches/openssl/openssl-3.5-allow-expired-certificates.patch /usr/local/src/
COPY patches/openssl/opt-openssl3-allow-expired.cnf /usr/local/src/
RUN set -euo pipefail \
 && mkdir -p /tmp/ossl-srpm \
 && cd /tmp/ossl-srpm \
 && dnf download --source --enablerepo=amazonlinux-source openssl \
 && rpm -ivh openssl-*.src.rpm \
 && rpmbuild -bp --nodeps /root/rpmbuild/SPECS/openssl.spec >/dev/null \
 && OSSL_SRC="$(find /root/rpmbuild/BUILD -maxdepth 3 -name Configure -exec dirname {} \; | head -n 1)" \
 && OSSL_VER="$(basename "$OSSL_SRC" | sed 's/^openssl-//')" \
 && case "$(uname -m)" in \
      aarch64) SSLARCH="linux-aarch64" ;; \
      x86_64)  SSLARCH="linux-x86_64" ;; \
      *)       SSLARCH="linux-$(uname -m)" ;; \
    esac \
 && cd "$OSSL_SRC" \
 && patch -p1 --fuzz=0 < /usr/local/src/openssl-3.5-allow-expired-certificates.patch \
 && ./Configure \
      --prefix=/opt/openssl-allow-expired \
      --openssldir=/etc/pki/tls \
      --libdir=lib64 \
      --system-ciphers-file=/etc/crypto-policies/back-ends/opensslcnf.config \
      zlib enable-camellia enable-seed enable-rfc3779 enable-sctp enable-sslkeylog \
      enable-cms enable-md2 enable-rc5 enable-ktls -D_GNU_SOURCE \
      no-mdc2 no-ec2m no-sm2 no-sm4 no-atexit \
      shared "$SSLARCH" \
      -O2 -g -Wa,--noexecstack -DPURIFY \
      '-DDEVRANDOM="\"/dev/urandom\""' \
      -DOPENSSL_PEDANTIC_ZEROIZATION \
      -Wl,-rpath,/opt/openssl-allow-expired/lib64 \
      -Wl,--allow-multiple-definition \
 && make -s -j"$(nproc)" build_inst_sw \
 && make -s install_sw \
 && rm -rf /opt/openssl-allow-expired/include \
           /opt/openssl-allow-expired/lib64/*.a \
           /opt/openssl-allow-expired/lib64/pkgconfig \
           /opt/openssl-allow-expired/lib64/cmake \
           /opt/openssl-allow-expired/bin/c_rehash \
 && install -m 0644 /usr/local/src/opt-openssl3-allow-expired.cnf /opt/openssl-allow-expired/openssl.cnf \
 && echo "$OSSL_VER" > /opt/openssl-allow-expired/.version \
 && /opt/openssl-allow-expired/bin/openssl version \
 && rm -rf /tmp/ossl-srpm /root/rpmbuild/BUILD/openssl-* /root/rpmbuild/SOURCES/* /root/rpmbuild/SPECS/openssl.spec \
 && dnf clean all

#----------------
# 1. libmcrypt 2.5.8 & mhash 0.9.9.9 (not in Amazon Linux 2023 repos)
#----------------
COPY files/libmcrypt-2.5.8.tar.gz files/mhash-0.9.9.9.tar.bz2 /usr/local/src/
RUN tar xzf libmcrypt-2.5.8.tar.gz \
 && cd libmcrypt-2.5.8 \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && CC="$C11" CXX="$CXX11" ./configure --prefix=/opt/libmcrypt --disable-posix-threads \
 && make -j"$(nproc)" \
 && make install \
 && ln -sfn /opt/libmcrypt/lib /opt/libmcrypt/lib64 \
 && echo "/opt/libmcrypt/lib" > /etc/ld.so.conf.d/opt-libmcrypt.conf \
 && cd /usr/local/src \
 && tar xjf mhash-0.9.9.9.tar.bz2 \
 && cd mhash-0.9.9.9 \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && CC="$C11" ac_cv_func_malloc_0_nonnull=yes ./configure --prefix=/opt/mhash \
 && make -j"$(nproc)" \
 && make install \
 && ln -sfn /opt/mhash/lib /opt/mhash/lib64 \
 && echo "/opt/mhash/lib" > /etc/ld.so.conf.d/opt-mhash.conf \
 && ldconfig

#----------------
# 2. MySQL 4.0.30-Y2106-local (with Y2106 uint32 TIMESTAMP patch)
#----------------
COPY files/mysql-4.0.30.tar.gz /usr/local/src/
COPY patches/mysql-4.0.30/mysql-4.0.30-y2106-uint32-timestamp.patch /usr/local/src/
COPY etc/my.cnf.example-40 /etc/my.cnf.example-40
RUN tar xzf mysql-4.0.30.tar.gz \
 && cd mysql-4.0.30 \
 && patch -p1 --fuzz=0 < /usr/local/src/mysql-4.0.30-y2106-uint32-timestamp.patch \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && CC="$C11" \
    CXX="$CXX11" \
    CFLAGS="-O1 -fwrapv -fno-strict-aliasing -fno-delete-null-pointer-checks -DHAVE_GETHOSTBYNAME_R_GLIBC2_STYLE=1 -Dpthread_mutexattr_setkind_np=pthread_mutexattr_settype" \
    CXXFLAGS="-O1 -std=gnu++98 -fpermissive -fsigned-char -fwrapv -fno-strict-aliasing -fno-delete-null-pointer-checks -DHAVE_GETHOSTBYNAME_R_GLIBC2_STYLE=1 -Dpthread_mutexattr_setkind_np=pthread_mutexattr_settype" \
    ./configure --prefix=/opt/mysql40 --with-charset=ujis --with-extra-charsets=sjis --with-server-suffix=-Y2106-local \
 && (grep -q "^#define HAVE_GETHOSTBYNAME_R_GLIBC2_STYLE 1" config.h || echo "#define HAVE_GETHOSTBYNAME_R_GLIBC2_STYLE 1" >> config.h) \
 && make -j"$(nproc)" \
 && make install \
 && echo "/opt/mysql40/lib/mysql" > /etc/ld.so.conf.d/opt-mysql40.conf \
 && ldconfig \
 && ln -sfn /opt/mysql40 /opt/mysql \
 && ln -sfn /opt/mysql/lib/mysql/libmysqlclient.so /opt/mysql/lib/mysql/libmysqlclient_r.so \
 && ln -sfn /opt/mysql/lib/mysql/libmysqlclient.a  /opt/mysql/lib/mysql/libmysqlclient_r.a \
 && ln -sfn /opt/mysql/lib /opt/mysql/lib64 \
 && /opt/mysql40/bin/mysql --version \
 && /opt/mysql40/libexec/mysqld --version

#----------------
# 3. flex 2.5.4a & re2c 0.16 & lemon
#----------------
COPY files/flex-2.5.4a.tar.gz files/re2c-0.16.tar.gz files/lemon.c /usr/local/src/
RUN $C11 -o /usr/local/bin/lemon lemon.c \
 && tar xzf flex-2.5.4a.tar.gz \
 && (cd flex-2.5.4 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; && find . -name config.sub -exec cp "$CFG_SUB" {} \; && CC="$C11" ./configure --prefix=/opt/flex && make -j"$(nproc)" && make install) \
 && tar xzf re2c-0.16.tar.gz \
 && (cd re2c-0.16 && cp "$CFG_GUESS" "$CFG_SUB" . && CC="$C11" CXX="$CXX11" ./configure --prefix=/opt/re2c && make -j"$(nproc)" && make install)

#----------------
# 4. PHP 5.2.17-SecPatched (local-php layout: system OpenSSL 3.x API + CVE 01..12, no PHP-side expired-cert patch, exif disabled)
#----------------
COPY files/php-5.2.17.tar.bz2 /usr/local/src/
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
 && patch -p0 -b < /usr/local/src/php-patch/php_functions.patch \
 && patch -p1 < /usr/local/src/php-5.2.17-openssl3.patch \
 && for p in /usr/local/src/php-sec-patches/[0-9][0-9]-*.patch; do patch -p1 --fuzz=0 < "$p"; done \
 && CC="$C11" \
    CXX="$CXX11" \
    CFLAGS="-O2 -DATTRIBUTE_UNUSED=" \
    ./configure \
      --prefix=/usr/local/php \
      --with-apxs2=/usr/bin/apxs \
      --with-pear=/usr/local/pear \
      --disable-cgi \
      --enable-zend-multibyte \
      --enable-mbstring \
      --with-mysql=shared,/opt/mysql \
      --with-pdo-mysql=shared,/opt/mysql \
      --with-openssl=/usr \
      --with-mhash=shared,/opt/mhash \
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
 && sed -i '/libphp5.so/d' /etc/httpd/conf/httpd.conf \
 && /usr/local/php/bin/php -v

#----------------
# 5. Xdebug 2.2.7 & PHP/Apache sample config & PEAR (offline)
#----------------
COPY files/xdebug-2.2.7.tgz /usr/local/src/
COPY files/pear/ /usr/local/src/pear/
COPY etc/php.ini /etc/php.ini
COPY etc/php.d/ /etc/php.d/
COPY etc/httpd/conf.d/php.conf /etc/httpd/conf.d/php.conf
RUN EXT_DIR="$(/usr/local/php/bin/php-config --extension-dir)" \
 && sed -i "s|^extension_dir = .*|extension_dir = \"${EXT_DIR}\"|" /etc/php.d/custom.ini \
 && tar xzf /usr/local/src/xdebug-2.2.7.tgz -C /usr/local/src \
 && cd /usr/local/src/xdebug-2.2.7 \
 && /usr/local/php/bin/phpize \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && CC="$C11" ./configure --enable-xdebug --with-php-config=/usr/local/php/bin/php-config \
 && make -j"$(nproc)" \
 && cp modules/xdebug.so /usr/local/php/lib/php/extensions/xdebug52.so \
 && echo "LoadModule php5_module modules/libphp5.so" > /etc/httpd/conf.modules.d/10-php52.conf \
 && install -o apache -g apache -m 0770 -d /var/lib/php/session \
 && /usr/local/php/bin/pear install --offline /usr/local/src/pear/DB-1.7.14.tgz \
 && /usr/local/php/bin/pear install --offline /usr/local/src/pear/Var_Dump-1.0.4.tgz \
 && /usr/local/php/bin/pear install --offline /usr/local/src/pear/Log-1.12.9.tgz \
 && /usr/local/php/bin/pear install --offline /usr/local/src/pear/PHP_Beautifier-0.1.15.tgz

#----------------
# 6. Ruby 1.8.7-p374 (without ext/openssl) + mysql-ruby 2.8.2 + ruby-dbi 0.1.1
#----------------
COPY files.centos7/ruby-1.8.7-p374.tar.bz2 /usr/local/src/
COPY files/ruby/ /usr/local/src/ruby/
RUN tar xf /usr/local/src/ruby-1.8.7-p374.tar.bz2 -C /usr/local/src \
 && cd /usr/local/src/ruby-1.8.7-p374 \
 && rm -rf ext/openssl \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && CC="$C11 -fwrapv -fno-strict-aliasing" \
    CFLAGS="-O2 -fsigned-char -fwrapv -fno-strict-aliasing" \
    ./configure --prefix=/opt/ruby18 --enable-pthread \
 && make -j"$(nproc)" \
 && make install \
 && cp -a /opt/ruby18 /opt/ruby18-base \
 && /opt/ruby18/bin/ruby -e 'abort("10**80 failed") unless 10**80 == 100000000000000000000000000000000000000000000000000000000000000000000000000000000'

RUN cd /usr/local/src/ruby \
 && tar xzf mysql-ruby-2.8.2.tar.gz \
 && cd mysql-ruby-2.8.2 \
 && /opt/ruby18/bin/ruby extconf.rb --with-mysql-dir=/opt/mysql40 \
 && make -j"$(nproc)" \
 && make install DESTDIR=/opt/pkg-mysql-ruby \
 && make install

RUN cd /usr/local/src/ruby \
 && tar xzf rel-0-1-1.tar.gz \
 && cd ruby-dbi-rel-0-1-1 \
 && /opt/ruby18/bin/ruby setup.rb config --with=dbi,dbd_mysql \
 && /opt/ruby18/bin/ruby setup.rb setup \
 && find /opt/ruby18 -type f | sort > /tmp/ruby_before.txt \
 && /opt/ruby18/bin/ruby setup.rb install \
 && find /opt/ruby18 -type f | sort > /tmp/ruby_after.txt \
 && mkdir -p /opt/pkg-ruby-dbi \
 && comm -13 /tmp/ruby_before.txt /tmp/ruby_after.txt | xargs -r -I{} cp --parents -a {} /opt/pkg-ruby-dbi/ \
 && /opt/ruby18/bin/ruby -rmysql -rdbi -e 'puts "mysql-ruby & ruby-dbi OK: #{Mysql::VERSION}"'

#----------------
# 7. Package all RPMs into /build
#----------------
COPY secpatched/al2023/package-rpms.sh /usr/local/src/package-rpms.sh
RUN chmod +x /usr/local/src/package-rpms.sh && /usr/local/src/package-rpms.sh

WORKDIR /build
