#!/bin/bash
set -euo pipefail

DEB_ARCH="$(dpkg --print-architecture)"
MULTIARCH="$(dpkg-architecture -qDEB_HOST_MULTIARCH)"
LIBSSL_PKG="$(dpkg-query -S "/usr/lib/${MULTIARCH}/libssl.so.3" | cut -d: -f1 | head -n1)"
LIBXML_PKG="$(dpkg-query -S "/usr/lib/${MULTIARCH}/libxml2.so."* 2>/dev/null | cut -d: -f1 | head -n1)"
OUT=/build
STAGE=/tmp/deb-stage
rm -rf "$STAGE" && mkdir -p "$STAGE" "$OUT"

make_deb() {
  local name="$1"
  local ver="$2"
  local arch="$3"
  local dir="$STAGE/$name"
  dpkg-deb --root-owner-group --build "$dir" "$OUT/${name}_${ver}_${arch}.deb"
}

# 1. opt-mysql4
PKG="$STAGE/opt-mysql4"
mkdir -p "$PKG/DEBIAN" "$PKG/opt" "$PKG/etc/ld.so.conf.d"
cp -a /opt/mysql40 "$PKG/opt/"
echo "/opt/mysql40/lib/mysql" > "$PKG/etc/ld.so.conf.d/opt-mysql40.conf"
cp -a /etc/my.cnf.example-40 "$PKG/etc/my.cnf.example-40"
cat <<EOF > "$PKG/DEBIAN/control"
Package: opt-mysql4
Version: 4.0.30-1ubuntu2604
Section: database
Priority: optional
Architecture: ${DEB_ARCH}
Depends: libc6, libstdc++6, libgcc-s1, libncurses6, zlib1g, libcrypt1
Maintainer: local-build
Description: MySQL 4.0.30 (ujis/sjis) built for Ubuntu 26.04
EOF
cat <<'EOF' > "$PKG/DEBIAN/preinst"
#!/bin/sh
set -e
getent group mysql >/dev/null || groupadd -r mysql
getent passwd mysql >/dev/null || useradd -r -g mysql -d /var/lib/mysql -s /usr/sbin/nologin mysql
EOF
cat <<'EOF' > "$PKG/DEBIAN/postinst"
#!/bin/sh
set -e
ln -sfn /opt/mysql40 /opt/mysql
ldconfig
EOF
chmod 755 "$PKG/DEBIAN/preinst" "$PKG/DEBIAN/postinst"
make_deb opt-mysql4 4.0.30-1ubuntu2604 "$DEB_ARCH"

# 2. opt-httpd (Apache 2.2.34, --disable-ssl; Apache 2.4 mod_ssl handles HTTPS)
PKG="$STAGE/opt-httpd"
mkdir -p "$PKG/DEBIAN" "$PKG/opt"
cp -a /opt/apache22 "$PKG/opt/"
cat <<EOF > "$PKG/DEBIAN/control"
Package: opt-httpd
Version: 2.2.34-1ubuntu2604
Section: httpd
Priority: optional
Architecture: ${DEB_ARCH}
Depends: libc6, zlib1g, libcrypt1, libexpat1
Maintainer: local-build
Description: Apache HTTP Server 2.2.34 built for Ubuntu 26.04 (without mod_ssl)
EOF
make_deb opt-httpd 2.2.34-1ubuntu2604 "$DEB_ARCH"

# 3. local-flex
PKG="$STAGE/local-flex"
mkdir -p "$PKG/DEBIAN" "$PKG/opt"
cp -a /opt/flex "$PKG/opt/"
cat <<EOF > "$PKG/DEBIAN/control"
Package: local-flex
Version: 2.5.4-1ubuntu2604
Section: devel
Priority: optional
Architecture: ${DEB_ARCH}
Depends: libc6
Maintainer: local-build
Description: flex 2.5.4a for PHP 5.2 parser generation
EOF
make_deb local-flex 2.5.4-1ubuntu2604 "$DEB_ARCH"

# 4. local-re2c
PKG="$STAGE/local-re2c"
mkdir -p "$PKG/DEBIAN" "$PKG/opt"
cp -a /opt/re2c "$PKG/opt/"
cat <<EOF > "$PKG/DEBIAN/control"
Package: local-re2c
Version: 0.16-1ubuntu2604
Section: devel
Priority: optional
Architecture: ${DEB_ARCH}
Depends: libc6, libstdc++6, libgcc-s1
Maintainer: local-build
Description: re2c 0.16 for PHP 5.2 lexer generation
EOF
make_deb local-re2c 0.16-1ubuntu2604 "$DEB_ARCH"

# 5. local-php (linked purely to Ubuntu 26.04 system OpenSSL 3.x + SHA-1 + TLS 1.0 + allow-expired)
PKG="$STAGE/local-php"
mkdir -p "$PKG/DEBIAN" "$PKG/usr/local" "$PKG/usr/lib/apache2/modules" \
         "$PKG/etc/apache2/conf-available" "$PKG/etc/apache2/conf-enabled" \
         "$PKG/etc/apache2/mods-available" "$PKG/etc/apache2/mods-enabled" \
         "$PKG/etc/php.d"
cp -a /usr/local/php "$PKG/usr/local/"
cp -a /usr/lib/apache2/modules/libphp5.so "$PKG/usr/lib/apache2/modules/"
cp -a /etc/php.ini "$PKG/etc/php.ini"
cp -a /etc/php52-openssl3.cnf "$PKG/etc/php52-openssl3.cnf"
cp -a /etc/php.d/. "$PKG/etc/php.d/"
cp -a /etc/apache2/conf-available/php.conf "$PKG/etc/apache2/conf-available/php.conf"
ln -sfn ../conf-available/php.conf "$PKG/etc/apache2/conf-enabled/php.conf"
echo "LoadModule php5_module /usr/lib/apache2/modules/libphp5.so" > "$PKG/etc/apache2/mods-available/php52.load"
ln -sfn ../mods-available/php52.load "$PKG/etc/apache2/mods-enabled/php52.load"
cat <<EOF > "$PKG/DEBIAN/control"
Package: local-php
Version: 5.2.17-1ossl3allowexpiredubuntu2604
Section: web
Priority: optional
Architecture: ${DEB_ARCH}
Depends: ${LIBSSL_PKG}, opt-mysql4, apache2, ${LIBXML_PKG}, libmcrypt4, libmhash2, libpng16-16t64, libjpeg8, libfreetype6, libcrypt1, zlib1g
Maintainer: local-build
Description: PHP 5.2.17 CLI, Apache 2.4 module, extensions and Xdebug 2.2.7 (system OpenSSL 3.x)
 Linked to Ubuntu 26.04 system OpenSSL 3.x (libssl.so.3 / libcrypto.so.3) with
 SHA-1 support, TLS 1.0 fixed (tls://) + TLS 1.0-1.3 (ssl://), legacy provider (RC4/RC2/MD4),
 and expired certificate verification bypass.
EOF
cat <<'EOF' > "$PKG/DEBIAN/conffiles"
/etc/php.ini
/etc/php52-openssl3.cnf
EOF
cat <<'EOF' > "$PKG/DEBIAN/postinst"
#!/bin/sh
set -e
install -o www-data -g www-data -m 0770 -d /var/lib/php/session
EOF
chmod 755 "$PKG/DEBIAN/postinst"
make_deb local-php 5.2.17-1ossl3allowexpiredubuntu2604 "$DEB_ARCH"

# 6. local-pear
PKG="$STAGE/local-pear"
mkdir -p "$PKG/DEBIAN" "$PKG/usr/local"
cp -a /usr/local/pear "$PKG/usr/local/"
cat <<EOF > "$PKG/DEBIAN/control"
Package: local-pear
Version: 1.0-1ubuntu2604
Section: php
Priority: optional
Architecture: all
Depends: local-php
Maintainer: local-build
Description: PEAR packages (DB-1.7.14, Var_Dump, Log, PHP_Beautifier)
EOF
make_deb local-pear 1.0-1ubuntu2604 all

# 7. opt-ruby18 (built without ext/openssl)
PKG="$STAGE/opt-ruby18"
mkdir -p "$PKG/DEBIAN" "$PKG/opt"
cp -a /opt/ruby18-base "$PKG/opt/ruby18"
cat <<EOF > "$PKG/DEBIAN/control"
Package: opt-ruby18
Version: 1.8.7p374-1ubuntu2604
Section: ruby
Priority: optional
Architecture: ${DEB_ARCH}
Depends: libc6, zlib1g, libcrypt1
Maintainer: local-build
Description: Ruby 1.8.7-p374 built for Ubuntu 26.04 (without ext/openssl)
EOF
make_deb opt-ruby18 1.8.7p374-1ubuntu2604 "$DEB_ARCH"

# 8. mysql-ruby
PKG="$STAGE/mysql-ruby"
mkdir -p "$PKG/DEBIAN"
cp -a /opt/pkg-mysql-ruby/. "$PKG/"
cat <<EOF > "$PKG/DEBIAN/control"
Package: mysql-ruby
Version: 2.8.2-1ubuntu2604
Section: ruby
Priority: optional
Architecture: ${DEB_ARCH}
Depends: opt-ruby18, opt-mysql4
Maintainer: local-build
Description: MySQL/Ruby 2.8.2 for opt-ruby18 and opt-mysql4
EOF
make_deb mysql-ruby 2.8.2-1ubuntu2604 "$DEB_ARCH"

# 9. ruby-dbi
PKG="$STAGE/ruby-dbi"
mkdir -p "$PKG/DEBIAN"
cp -a /opt/pkg-ruby-dbi/. "$PKG/"
cat <<EOF > "$PKG/DEBIAN/control"
Package: ruby-dbi
Version: 0.1.1-1ubuntu2604
Section: ruby
Priority: optional
Architecture: all
Depends: opt-ruby18, mysql-ruby
Maintainer: local-build
Description: Ruby/DBI 0.1.1 with dbd_mysql for opt-ruby18
EOF
make_deb ruby-dbi 0.1.1-1ubuntu2604 all

# Copy standalone xdebug52.so matching rpm/ layout
cp -a /usr/local/php/lib/php/extensions/xdebug52.so "$OUT/xdebug52.so"
ls -lh "$OUT/"
