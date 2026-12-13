ARG BASE_IMAGE=alpine:latest
FROM ${BASE_IMAGE}

RUN apk add --no-cache \
    bash build-base gcc g++ make patch diffutils file tar gzip bzip2 xz findutils coreutils \
    automake autoconf libtool abuild curl perl linux-headers \
    openssl openssl-dev \
    ncurses-dev libxml2-dev apache2 apache2-dev apache2-ssl \
    zlib-dev libjpeg-turbo-dev libpng-dev freetype-dev \
    libmcrypt-dev expat-dev bison flex

ENV CFG_GUESS="/usr/share/abuild/config.guess" \
    CFG_SUB="/usr/share/abuild/config.sub" \
    C15="gcc -std=gnu89 -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -fpermissive -fsigned-char -fcommon -Wno-implicit-function-declaration -Wno-implicit-int -Wno-incompatible-pointer-types -Wno-int-conversion -Wno-return-mismatch" \
    CXX15="g++ -std=gnu++98 -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 -fpermissive -fsigned-char"

WORKDIR /usr/local/src

#----------------
# 0. Isolated OpenSSL 3.x with allow-expired-certificates patch under /opt/openssl-allow-expired
#    Built from upstream OpenSSL matching Alpine's installed version so ABI/SONAME match OS apache2-ssl.
#    NEVER registered in /etc/ld-musl-*.path (used only by httpd via LD_LIBRARY_PATH + OPENSSL_CONF).
#----------------
COPY patches/openssl/openssl-3.5-allow-expired-certificates.patch /usr/local/src/
COPY patches/openssl/opt-openssl3-generic-allow-expired.cnf /usr/local/src/
RUN set -euo pipefail \
 && OSSL_VER="$(openssl version | awk '{print $2}')" \
 && case "$(uname -m)" in \
      x86_64)  OSSL_TARGET=linux-x86_64 ;; \
      aarch64) OSSL_TARGET=linux-aarch64 ;; \
      *)       OSSL_TARGET=linux-generic64 ;; \
    esac \
 && mkdir -p /tmp/ossl-src \
 && cd /tmp/ossl-src \
 && curl -fsSL "https://github.com/openssl/openssl/releases/download/openssl-${OSSL_VER}/openssl-${OSSL_VER}.tar.gz" -o openssl.tar.gz \
 && tar xzf openssl.tar.gz \
 && cd "openssl-${OSSL_VER}" \
 && patch -p1 --fuzz=0 < /usr/local/src/openssl-3.5-allow-expired-certificates.patch \
 && ./Configure \
      --prefix=/opt/openssl-allow-expired \
      --openssldir=/etc/ssl \
      --libdir=lib \
      enable-camellia enable-seed enable-rfc3779 enable-cms enable-md2 enable-rc5 enable-ktls \
      no-mdc2 no-ec2m no-sm2 no-sm4 no-tests \
      shared "$OSSL_TARGET" \
      -O2 -Wa,--noexecstack -DOPENSSL_USE_NODELETE \
      -Wl,-rpath,/opt/openssl-allow-expired/lib \
 && make -s -j"$(nproc)" build_sw \
 && make -s install_sw \
 && rm -rf /opt/openssl-allow-expired/include \
           /opt/openssl-allow-expired/lib/*.a \
           /opt/openssl-allow-expired/lib/pkgconfig \
           /opt/openssl-allow-expired/lib/cmake \
           /opt/openssl-allow-expired/bin/c_rehash \
 && ln -sfn lib /opt/openssl-allow-expired/lib64 \
 && install -m 0644 /usr/local/src/opt-openssl3-generic-allow-expired.cnf /opt/openssl-allow-expired/openssl.cnf \
 && echo "$OSSL_VER" > /opt/openssl-allow-expired/.version \
 && /opt/openssl-allow-expired/bin/openssl version \
 && rm -rf /tmp/ossl-src

#----------------
# 1. mhash 0.9.9.9 (not in Alpine repos; libmcrypt is provided by Alpine libmcrypt-dev)
#----------------
COPY files/mhash-0.9.9.9.tar.bz2 /usr/local/src/
RUN tar xjf mhash-0.9.9.9.tar.bz2 \
 && cd mhash-0.9.9.9 \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && CC="$C15" ac_cv_func_malloc_0_nonnull=yes ./configure --prefix=/opt/mhash \
 && make -j"$(nproc)" \
 && make install

#----------------
# 2. MySQL 4.0.30 (with Y2106 uint32 TIMESTAMP patch, musl libc compatible)
#----------------
COPY files/mysql-4.0.30.tar.gz /usr/local/src/
COPY patches/mysql-4.0.30/mysql-4.0.30-y2106-uint32-timestamp.patch /usr/local/src/
COPY etc/my.cnf.example-40 /etc/my.cnf.example-40
RUN tar xzf mysql-4.0.30.tar.gz \
 && cd mysql-4.0.30 \
 && patch -p1 --fuzz=0 < /usr/local/src/mysql-4.0.30-y2106-uint32-timestamp.patch \
 && find . -name config.guess -exec cp "$CFG_GUESS" {} \; \
 && find . -name config.sub   -exec cp "$CFG_SUB" {} \; \
 && sed -i 's/getconf GNU_LIBPTHREAD_VERSION/echo NPTL/' configure \
 && CC="$C15" \
    CXX="$CXX15" \
    CFLAGS="-O1 -D_GNU_SOURCE -fwrapv -fno-strict-aliasing -fno-delete-null-pointer-checks -fno-builtin-stpcpy -fno-tree-loop-distribute-patterns -DHAVE_GETHOSTBYNAME_R_GLIBC2_STYLE=1 -Dpthread_mutexattr_setkind_np=pthread_mutexattr_settype" \
    CXXFLAGS="-O1 -D_GNU_SOURCE -std=gnu++98 -fpermissive -fsigned-char -fwrapv -fno-strict-aliasing -fno-delete-null-pointer-checks -fno-builtin-stpcpy -fno-tree-loop-distribute-patterns -DHAVE_GETHOSTBYNAME_R_GLIBC2_STYLE=1 -Dpthread_mutexattr_setkind_np=pthread_mutexattr_settype" \
    LDFLAGS="-Wl,-rpath,/opt/mysql40/lib/mysql" \
    ./configure --prefix=/opt/mysql40 --with-charset=ujis --with-extra-charsets=sjis --with-server-suffix=-Y2106-local \
 && (grep -q "^#define HAVE_GETHOSTBYNAME_R_GLIBC2_STYLE 1" config.h || echo "#define HAVE_GETHOSTBYNAME_R_GLIBC2_STYLE 1" >> config.h) \
 && make -j"$(nproc)" \
 && make install \
 && ln -sfn /opt/mysql40 /opt/mysql \
 && ln -sfn /opt/mysql/lib/mysql/libmysqlclient.so /opt/mysql/lib/mysql/libmysqlclient_r.so \
 && ln -sfn /opt/mysql/lib/mysql/libmysqlclient.a  /opt/mysql/lib/mysql/libmysqlclient_r.a \
 && ln -sfn /opt/mysql/lib /opt/mysql/lib64 \
 && /opt/mysql40/bin/mysql --no-defaults --version \
 && /opt/mysql40/libexec/mysqld --no-defaults --version

#----------------
# 3. flex 2.5.4a & re2c 0.16 & lemon
#----------------
COPY files/flex-2.5.4a.tar.gz files/re2c-0.16.tar.gz files/lemon.c /usr/local/src/
RUN $C15 -o /usr/local/bin/lemon lemon.c \
 && tar xzf flex-2.5.4a.tar.gz \
 && (cd flex-2.5.4 && CC="$C15" ./configure --prefix=/opt/flex && make -j"$(nproc)" && make install) \
 && tar xzf re2c-0.16.tar.gz \
 && (cd re2c-0.16 && cp "$CFG_GUESS" "$CFG_SUB" . && CC="$C15" CXX="$CXX15" ./configure --prefix=/opt/re2c && make -j"$(nproc)" && make install)

#----------------
# 4. PHP 5.2.17-SecPatched (local-php layout: system OpenSSL 3.x API + CVE 01..12, no PHP-side expired-cert patch, ext/exif disabled)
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
 && sed -i 's/APXS_MPM=`\$APXS -q MPM_NAME`/APXS_MPM=prefork/g' configure \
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
      --with-apxs2=/usr/bin/apxs \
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
 && sed -i '/libphp5.so/d' /etc/apache2/httpd.conf \
 && /usr/local/php/bin/php -v

#----------------
# 5. Xdebug 2.2.7 & PHP/Apache sample config & PEAR (offline)
#----------------
COPY files/xdebug-2.2.7.tgz /usr/local/src/
COPY files/pear/ /usr/local/src/pear/
COPY etc/php.ini /etc/php.ini
COPY etc/php.d/ /etc/php.d/
COPY etc/httpd/conf.d/php.conf /etc/apache2/conf.d/php.conf
RUN EXT_DIR="$(/usr/local/php/bin/php-config --extension-dir)" \
 && sed -i "s|^extension_dir = .*|extension_dir = \"${EXT_DIR}\"|" /etc/php.d/custom.ini \
 && tar xzf /usr/local/src/xdebug-2.2.7.tgz -C /usr/local/src \
 && cd /usr/local/src/xdebug-2.2.7 \
 && /usr/local/php/bin/phpize \
 && CC="$C15" ./configure --enable-xdebug --with-php-config=/usr/local/php/bin/php-config \
 && make -j"$(nproc)" \
 && cp modules/xdebug.so /usr/local/php/lib/php/extensions/xdebug52.so \
 && echo "LoadModule php5_module /usr/lib/apache2/libphp5.so" > /etc/apache2/conf.d/10-php52.conf \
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
 && CC="$C15 -fwrapv -fno-strict-aliasing" \
    CFLAGS="-O2 -D_GNU_SOURCE -fsigned-char -fwrapv -fno-strict-aliasing" \
    ./configure --prefix=/opt/ruby18 --enable-pthread \
 && make -j"$(nproc)" \
 && make install \
 && cp -a /opt/ruby18 /opt/ruby18-base \
 && /opt/ruby18/bin/ruby -e 'abort("10**80 failed") unless 10**80 == 100000000000000000000000000000000000000000000000000000000000000000000000000000000'

RUN cd /usr/local/src/ruby \
 && tar xzf mysql-ruby-2.8.2.tar.gz \
 && cd mysql-ruby-2.8.2 \
 && PATH="/opt/mysql40/bin:$PATH" /opt/ruby18/bin/ruby extconf.rb --with-mysql-config=/opt/mysql40/bin/mysql_config --with-dldflags="-Wl,-rpath,/opt/mysql40/lib/mysql" \
 && make -j"$(nproc)" \
 && make install DESTDIR=/opt/pkg-mysql-ruby \
 && make install \
 && readelf -d /opt/ruby18/lib/ruby/site_ruby/1.8/*/mysql.so | grep -q "libmysqlclient.so.12"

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
# 7. Package all native Alpine .apk packages into /build
#----------------
COPY secpatched/alpine/package-apks.sh /usr/local/src/package-apks.sh
RUN chmod +x /usr/local/src/package-apks.sh && /usr/local/src/package-apks.sh

WORKDIR /build
