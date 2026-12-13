#!/bin/bash
set -euo pipefail

ARCH="$(apk --print-arch)"
WORK=/tmp/apkbuild
REPO=/tmp/apkrepo
OUT=/build
mkdir -p "$WORK" "$REPO" "$OUT"

# Generate ephemeral signing key for local apk repo
export PACKAGER="SecPatched Maintainer <root@localhost>"
abuild-keygen -a -n -q

OSSL_VER="$(cat /opt/openssl-allow-expired/.version)"

build_apk() {
  local name="$1"
  local dir="$WORK/$name"
  (cd "$dir" && abuild -F -P "$REPO" -d rootpkg)
}

# 0. opt-openssl-allow-expired
mkdir -p "$WORK/opt-openssl-allow-expired"
cat <<EOF > "$WORK/opt-openssl-allow-expired/APKBUILD"
pkgname=opt-openssl-allow-expired
pkgver=${OSSL_VER}
pkgrel=0
pkgdesc="Isolated OpenSSL 3.x allowing expired certificates under /opt/openssl-allow-expired"
url="https://github.com/tukiyo/mysql4.0php5.2"
arch="${ARCH}"
license="Apache-2.0"
depends="musl"
options="!check !strip !tracedeps !fhs"

package() {
  mkdir -p "\$pkgdir/opt" "\$pkgdir/usr/share/doc/opt-openssl-allow-expired"
  cp -a /opt/openssl-allow-expired "\$pkgdir/opt/"
  rm -f "\$pkgdir/opt/openssl-allow-expired/.version"
  cp -a /usr/local/src/openssl-3.5-allow-expired-certificates.patch "\$pkgdir/usr/share/doc/opt-openssl-allow-expired/"
  cat <<'OPENRC' > "\$pkgdir/usr/share/doc/opt-openssl-allow-expired/apache2-openssl-allow-expired.env.example"
# For OpenRC (/etc/conf.d/apache2) or container entrypoint:
export LD_LIBRARY_PATH="/opt/openssl-allow-expired/lib"
export OPENSSL_CONF="/opt/openssl-allow-expired/openssl.cnf"
OPENRC
}
EOF
build_apk opt-openssl-allow-expired

# 1. opt-mhash
mkdir -p "$WORK/opt-mhash"
cat <<EOF > "$WORK/opt-mhash/APKBUILD"
pkgname=opt-mhash
pkgver=0.9.9.9
pkgrel=0
pkgdesc="mhash 0.9.9.9 built from source under /opt/mhash for Alpine Linux"
url="https://github.com/tukiyo/mysql4.0php5.2"
arch="${ARCH}"
license="LGPL-2.0-or-later"
depends="musl"
options="!check !strip !tracedeps !fhs"

package() {
  mkdir -p "\$pkgdir/opt"
  cp -a /opt/mhash "\$pkgdir/opt/"
}
EOF
build_apk opt-mhash

# 2. opt-mysql4
mkdir -p "$WORK/opt-mysql4"
cat <<EOF > "$WORK/opt-mysql4/APKBUILD"
pkgname=opt-mysql4
pkgver=4.0.30
pkgrel=0
pkgdesc="MySQL 4.0.30-Y2106-local (ujis/sjis, Y2106 uint32 TIMESTAMP) for Alpine Linux"
url="https://github.com/tukiyo/mysql4.0php5.2"
arch="${ARCH}"
license="GPL-2.0-only"
depends="musl libstdc++ libgcc ncurses-libs zlib"
options="!check !strip !tracedeps !fhs"
install="opt-mysql4.pre-install opt-mysql4.post-install"

package() {
  mkdir -p "\$pkgdir/opt" "\$pkgdir/etc" "\$pkgdir/usr/share/doc/opt-mysql4"
  cp -a /opt/mysql40 "\$pkgdir/opt/"
  cp -a /etc/my.cnf.example-40 "\$pkgdir/etc/my.cnf.example-40"
  cp -a /usr/local/src/mysql-4.0.30-y2106-uint32-timestamp.patch "\$pkgdir/usr/share/doc/opt-mysql4/"
}
EOF
cat <<'EOF' > "$WORK/opt-mysql4/opt-mysql4.pre-install"
#!/bin/sh
addgroup -S mysql 2>/dev/null || true
adduser -S -D -H -h /var/lib/mysql -s /sbin/nologin -G mysql mysql 2>/dev/null || true
exit 0
EOF
cat <<'EOF' > "$WORK/opt-mysql4/opt-mysql4.post-install"
#!/bin/sh
ln -sfn /opt/mysql40 /opt/mysql
exit 0
EOF
build_apk opt-mysql4

# 3. local-flex
mkdir -p "$WORK/local-flex"
cat <<EOF > "$WORK/local-flex/APKBUILD"
pkgname=local-flex
pkgver=2.5.4
pkgrel=0
pkgdesc="flex 2.5.4a for PHP 5.2 parser generation"
url="https://github.com/tukiyo/mysql4.0php5.2"
arch="${ARCH}"
license="BSD-2-Clause"
depends="musl"
options="!check !strip !tracedeps !fhs"

package() {
  mkdir -p "\$pkgdir/opt"
  cp -a /opt/flex "\$pkgdir/opt/"
}
EOF
build_apk local-flex

# 4. local-re2c
mkdir -p "$WORK/local-re2c"
cat <<EOF > "$WORK/local-re2c/APKBUILD"
pkgname=local-re2c
pkgver=0.16
pkgrel=0
pkgdesc="re2c 0.16 for PHP 5.2 lexer generation"
url="https://github.com/tukiyo/mysql4.0php5.2"
arch="${ARCH}"
license="Public-Domain"
depends="musl libstdc++ libgcc"
options="!check !strip !tracedeps !fhs"

package() {
  mkdir -p "\$pkgdir/opt"
  cp -a /opt/re2c "\$pkgdir/opt/"
}
EOF
build_apk local-re2c

# 5. local-php (zero /etc/* files, PEAR split to local-pear, bin/php stripped only, ext/exif disabled)
mkdir -p "$WORK/local-php"
cat <<EOF > "$WORK/local-php/APKBUILD"
pkgname=local-php
pkgver=5.2.17
pkgrel=2
pkgdesc="PHP 5.2.17-SecPatched (5.2.17+sec202612) with CVE 01..12 backports for Alpine Linux"
url="https://github.com/tukiyo/mysql4.0php5.2"
arch="${ARCH}"
license="PHP-3.01"
depends="musl libssl3 libcrypto3 opt-mysql4 opt-mhash libmcrypt apache2 libxml2 libpng libjpeg-turbo freetype zlib"
options="!check !strip !tracedeps !fhs"
install="local-php.post-install"

package() {
  mkdir -p "\$pkgdir/usr/local" "\$pkgdir/usr/lib/apache2" \
           "\$pkgdir/usr/share/doc/local-php/patches" \
           "\$pkgdir/usr/share/doc/local-php/etc-samples/php.d" \
           "\$pkgdir/usr/share/doc/local-php/etc-samples/apache2/conf.d"
  cp -a /usr/local/php "\$pkgdir/usr/local/"
  rm -f "\$pkgdir/usr/local/php/bin/pear" \
        "\$pkgdir/usr/local/php/bin/peardev" \
        "\$pkgdir/usr/local/php/bin/pecl" \
        "\$pkgdir/usr/local/php/bin/php_beautifier" \
        "\$pkgdir/usr/local/php/bin/gen_php_doc.sh" \
        "\$pkgdir/usr/local/php/lib/php/extensions/xdebug52.so"
  cp -a /usr/lib/apache2/libphp5.so "\$pkgdir/usr/lib/apache2/"
  strip "\$pkgdir/usr/local/php/bin/php"
  cp -a /usr/local/src/CHANGELOG.md "\$pkgdir/usr/share/doc/local-php/CHANGELOG.md"
  cp -a /usr/local/src/php-5.2.17-openssl3.patch "\$pkgdir/usr/share/doc/local-php/patches/"
  cp -a /usr/local/src/php-sec-patches/. "\$pkgdir/usr/share/doc/local-php/patches/"
  cp -a /etc/php.ini "\$pkgdir/usr/share/doc/local-php/etc-samples/php.ini"
  cp -a /etc/php.d/. "\$pkgdir/usr/share/doc/local-php/etc-samples/php.d/"
  cp -a /etc/apache2/conf.d/php.conf "\$pkgdir/usr/share/doc/local-php/etc-samples/apache2/conf.d/php.conf"
  cp -a /etc/apache2/conf.d/10-php52.conf "\$pkgdir/usr/share/doc/local-php/etc-samples/apache2/conf.d/10-php52.conf"
}
EOF
cat <<'EOF' > "$WORK/local-php/local-php.post-install"
#!/bin/sh
install -o apache -g apache -m 0770 -d /var/lib/php/session 2>/dev/null || mkdir -p /var/lib/php/session
exit 0
EOF
build_apk local-php

# 6. local-pear
mkdir -p "$WORK/local-pear"
cat <<EOF > "$WORK/local-pear/APKBUILD"
pkgname=local-pear
pkgver=1.0
pkgrel=0
pkgdesc="PEAR packages (DB-1.7.14, Var_Dump, Log, PHP_Beautifier) for local-php 5.2.17"
url="https://github.com/tukiyo/mysql4.0php5.2"
arch="noarch"
license="PHP-3.01"
depends="local-php"
options="!check !strip !tracedeps !fhs"

package() {
  mkdir -p "\$pkgdir/usr/local" "\$pkgdir/usr/local/php/bin"
  cp -a /usr/local/pear "\$pkgdir/usr/local/"
  for f in pear peardev pecl php_beautifier gen_php_doc.sh; do
    if [ -e "/usr/local/php/bin/\$f" ]; then
      cp -a "/usr/local/php/bin/\$f" "\$pkgdir/usr/local/php/bin/"
    fi
  done
}
EOF
build_apk local-pear

# 7. opt-ruby18
mkdir -p "$WORK/opt-ruby18"
cat <<EOF > "$WORK/opt-ruby18/APKBUILD"
pkgname=opt-ruby18
pkgver=1.8.7_p374
pkgrel=0
pkgdesc="Ruby 1.8.7-p374 built for Alpine Linux (without ext/openssl)"
url="https://github.com/tukiyo/mysql4.0php5.2"
arch="${ARCH}"
license="Ruby"
depends="musl zlib"
options="!check !strip !tracedeps !fhs"

package() {
  mkdir -p "\$pkgdir/opt"
  cp -a /opt/ruby18-base "\$pkgdir/opt/ruby18"
}
EOF
build_apk opt-ruby18

# 8. mysql-ruby
mkdir -p "$WORK/mysql-ruby"
cat <<EOF > "$WORK/mysql-ruby/APKBUILD"
pkgname=mysql-ruby
pkgver=2.8.2
pkgrel=0
pkgdesc="MySQL/Ruby 2.8.2 for opt-ruby18 and opt-mysql4"
url="https://github.com/tukiyo/mysql4.0php5.2"
arch="${ARCH}"
license="Ruby"
depends="opt-ruby18 opt-mysql4"
options="!check !strip !tracedeps !fhs"

package() {
  mkdir -p "\$pkgdir"
  cp -a /opt/pkg-mysql-ruby/. "\$pkgdir/"
}
EOF
build_apk mysql-ruby

# 9. ruby-dbi
mkdir -p "$WORK/ruby-dbi"
cat <<EOF > "$WORK/ruby-dbi/APKBUILD"
pkgname=ruby-dbi
pkgver=0.1.1
pkgrel=0
pkgdesc="Ruby/DBI 0.1.1 (dbi + dbd_mysql) for opt-ruby18"
url="https://github.com/tukiyo/mysql4.0php5.2"
arch="noarch"
license="BSD-3-Clause"
depends="opt-ruby18 mysql-ruby"
options="!check !strip !tracedeps !fhs"

package() {
  mkdir -p "\$pkgdir"
  cp -a /opt/pkg-ruby-dbi/. "\$pkgdir/"
}
EOF
build_apk ruby-dbi

find "$REPO" -name '*.apk' -exec cp -a {} "$OUT/" \;
cp -a /usr/local/php/lib/php/extensions/xdebug52.so "$OUT/"
ls -lh "$OUT/"
