#!/bin/bash
set -euo pipefail

ARCH="$(apk --print-arch)"
WORK=/tmp/apkbuild
REPO=/tmp/apkrepo
OUT=/build
mkdir -p "$WORK" "$REPO" "$OUT"

export PACKAGER="SecPatched Maintainer <root@localhost>"
abuild-keygen -a -n -q

build_apk() {
  local name="$1"
  local dir="$WORK/$name"
  (cd "$dir" && abuild -F -P "$REPO" -d rootpkg)
}

# 1. opt-httpd22-2.2.34-r1.apk
mkdir -p "$WORK/opt-httpd22"
cat <<EOF > "$WORK/opt-httpd22/APKBUILD"
pkgname=opt-httpd22
pkgver=2.2.34
pkgrel=1
pkgdesc="Apache HTTP Server 2.2.34-SecPatched (OpenSSL 3.5.x + post-EOL CVE backports 01..12) under /opt/httpd22"
url="https://github.com/tukiyo/mysql4.0php5.2"
arch="${ARCH}"
license="Apache-2.0"
depends="musl apr apr-util expat zlib libssl3 libcrypto3"
options="!check !strip !tracedeps !fhs"
install="opt-httpd22.pre-install"

package() {
  mkdir -p "\$pkgdir/opt" \
           "\$pkgdir/etc/init.d" \
           "\$pkgdir/usr/share/doc/opt-httpd22/patches/openssl" \
           "\$pkgdir/usr/share/doc/opt-httpd22/patches/security"
  cp -a /opt/httpd22 "\$pkgdir/opt/"
  rm -f "\$pkgdir/opt/httpd22/modules/libphp5.so"
  cp -a /usr/local/src/httpd22-patches/README.md "\$pkgdir/usr/share/doc/opt-httpd22/README.patches.md"
  cp -a /usr/local/src/httpd22-patches/openssl/. "\$pkgdir/usr/share/doc/opt-httpd22/patches/openssl/"
  cp -a /usr/local/src/httpd22-patches/security/. "\$pkgdir/usr/share/doc/opt-httpd22/patches/security/"

  cat <<'INIT' > "\$pkgdir/etc/init.d/opt-httpd22"
#!/sbin/openrc-run
description="Apache HTTP Server 2.2.34-SecPatched (/opt/httpd22)"
command="/opt/httpd22/bin/httpd"
command_args="-k start"
pidfile="/opt/httpd22/logs/httpd.pid"
extra_started_commands="reload graceful"

depend() {
  need net
  after firewall
}

start_pre() {
  [ -f /etc/conf.d/opt-httpd22 ] && . /etc/conf.d/opt-httpd22
  \$command -t >/dev/null
}

stop() {
  ebegin "Stopping opt-httpd22"
  \$command -k graceful-stop
  eend \$?
}

reload() {
  ebegin "Reloading opt-httpd22"
  \$command -k graceful
  eend \$?
}

graceful() {
  reload
}
INIT
  chmod 0755 "\$pkgdir/etc/init.d/opt-httpd22"

  cat <<'ENVEX' > "\$pkgdir/usr/share/doc/opt-httpd22/opt-httpd22-openssl-allow-expired.env.example"
# Copy to /etc/conf.d/opt-httpd22 (for OpenRC) or source before starting /opt/httpd22/bin/httpd:
export LD_LIBRARY_PATH="/opt/openssl-allow-expired/lib"
export OPENSSL_CONF="/opt/openssl-allow-expired/openssl.cnf"
ENVEX
}
EOF
cat <<'EOF' > "$WORK/opt-httpd22/opt-httpd22.pre-install"
#!/bin/sh
addgroup -S apache 2>/dev/null || true
adduser -S -D -H -h /opt/httpd22/htdocs -s /sbin/nologin -G apache apache 2>/dev/null || true
exit 0
EOF
build_apk opt-httpd22

# 2. local-php-httpd22-5.2.17-r2.apk
EXT_DIR="$(/usr/local/php/bin/php-config --extension-dir)"
sed -i "s|^extension_dir = .*|extension_dir = \"${EXT_DIR}\"|" /etc/php.d/custom.ini

mkdir -p "$WORK/local-php-httpd22"
cat <<EOF > "$WORK/local-php-httpd22/APKBUILD"
pkgname=local-php-httpd22
pkgver=5.2.17
pkgrel=2
pkgdesc="PHP 5.2.17-SecPatched (non-ZTS) + Apache 2.2 mod_php5 (/opt/httpd22/modules/libphp5.so) for Alpine Linux"
url="https://github.com/tukiyo/mysql4.0php5.2"
arch="${ARCH}"
license="PHP-3.01"
provides="local-php=5.2.17-r2"
depends="musl libssl3 libcrypto3 opt-mysql4 opt-mhash libmcrypt opt-httpd22 libxml2 libpng libjpeg-turbo freetype zlib"
options="!check !strip !tracedeps !fhs"
install="local-php-httpd22.post-install"

package() {
  mkdir -p "\$pkgdir/usr/local" \
           "\$pkgdir/opt/httpd22/modules" \
           "\$pkgdir/usr/share/doc/local-php/patches" \
           "\$pkgdir/usr/share/doc/local-php/etc-samples/php.d"
  cp -a /usr/local/php "\$pkgdir/usr/local/"
  rm -f "\$pkgdir/usr/local/php/bin/pear" \
        "\$pkgdir/usr/local/php/bin/peardev" \
        "\$pkgdir/usr/local/php/bin/pecl" \
        "\$pkgdir/usr/local/php/bin/php_beautifier" \
        "\$pkgdir/usr/local/php/bin/gen_php_doc.sh" \
        "\$pkgdir/usr/local/php/lib/php/extensions/xdebug52-httpd22.so"
  cp -a /opt/httpd22/modules/libphp5.so "\$pkgdir/opt/httpd22/modules/"
  strip "\$pkgdir/usr/local/php/bin/php"
  cp -a /usr/local/src/CHANGELOG.md "\$pkgdir/usr/share/doc/local-php/CHANGELOG.md"
  cp -a /usr/local/src/php-5.2.17-openssl3.patch "\$pkgdir/usr/share/doc/local-php/patches/"
  cp -a /usr/local/src/php-sec-patches/. "\$pkgdir/usr/share/doc/local-php/patches/"
  cp -a /etc/php.ini "\$pkgdir/usr/share/doc/local-php/etc-samples/php.ini"
  cp -a /etc/php.d/. "\$pkgdir/usr/share/doc/local-php/etc-samples/php.d/"
  cp -a /opt/httpd22/conf/extra/php52.conf.example "\$pkgdir/usr/share/doc/local-php/etc-samples/httpd22-php52.conf"
}
EOF
cat <<'EOF' > "$WORK/local-php-httpd22/local-php-httpd22.post-install"
#!/bin/sh
install -o apache -g apache -m 0770 -d /var/lib/php/session 2>/dev/null || mkdir -p /var/lib/php/session
exit 0
EOF
build_apk local-php-httpd22

find "$REPO" -name '*.apk' -exec cp -a {} "$OUT/" \;
cp -a /usr/local/php/lib/php/extensions/xdebug52-httpd22.so "$OUT/"
ls -lh "$OUT/"
