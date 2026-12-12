%global debug_package %{nil}
Name:           php8.4-mysql40
Version:        1.0.1
Release:        1%{?dist}
Summary:        Native PHP 8.4 extension for MySQL 4.0 (statically linked libmysqlclient.a)
License:        PHP-3.01 and GPLv2
Requires:       php8.4-common >= 8.4.0, php8.4-common < 8.5.0
AutoReqProv:    no

%description
Native PHP 8.4 extension (mysql40.so) built against AlmaLinux 10 AppStream
php8.4-devel with MySQL 4.0.30 libmysqlclient.a (-fPIC, --without-openssl)
statically linked and symbol-isolated (-Bsymbolic, --exclude-libs,ALL,
version-script) so it never collides with system libmariadb or OpenSSL 3.

Provides the classic PHP 5.2 mysql_* functions returning real PHP resource
handles, supporting MySQL 4.0 protocol and 16-byte scramble_323 auth.

Also installs /usr/src/php8.4-mysql40/ and /usr/local/sbin/rebuild_mysql40.sh
for one-command phpize rebuilds after `dnf upgrade php8.4-*`.

%install
EXT_DIR="$(php-config --extension-dir)"
mkdir -p %{buildroot}${EXT_DIR} \
         %{buildroot}/etc/php.d \
         %{buildroot}/usr/src/php8.4-mysql40/ext-mysql40 \
         %{buildroot}/usr/src/php8.4-mysql40/mysql40-client \
         %{buildroot}/usr/local/sbin
cp -a ${EXT_DIR}/mysql40.so %{buildroot}${EXT_DIR}/mysql40.so
cp -a /etc/php.d/40-mysql40.ini %{buildroot}/etc/php.d/40-mysql40.ini
cp -a /usr/src/php8.4-mysql40/ext-mysql40/. %{buildroot}/usr/src/php8.4-mysql40/ext-mysql40/
cp -a /usr/src/php8.4-mysql40/mysql40-client/. %{buildroot}/usr/src/php8.4-mysql40/mysql40-client/
cp -a /usr/local/sbin/rebuild_mysql40.sh %{buildroot}/usr/local/sbin/rebuild_mysql40.sh

%files
/usr/lib64/php/modules/mysql40.so
%config(noreplace) /etc/php.d/40-mysql40.ini
/usr/src/php8.4-mysql40
/usr/local/sbin/rebuild_mysql40.sh

%changelog
* Sun Dec 13 2026 Local Maintainer <root@localhost> - 1.0.1-1
- Fix php-fpm request-shutdown UAF/SIGSEGV by guarding open_links HashTable access after RSHUTDOWN (open_links_active flag).

* Sat Dec 12 2026 Local Maintainer <root@localhost> - 1.0.0-1
- Initial AlmaLinux 10 AppStream PHP 8.4 native mysql40.so extension with statically linked MySQL 4.0.30 libmysqlclient.a and rebuild_mysql40.sh.
