#!/bin/bash
set -euo pipefail

TOPDIR=/root/rpmbuild
OUTDIR=/build
mkdir -p "$TOPDIR"/{BUILD,BUILDROOT,RPMS,SOURCES,SPECS,SRPMS} "$OUTDIR"

build_spec() {
  local name="$1"
  cat > "$TOPDIR/SPECS/${name}.spec"
  QA_RPATHS=0x003F rpmbuild --define "_topdir $TOPDIR" --define "dist .el6" -bb "$TOPDIR/SPECS/${name}.spec"
}

# 1. opt-mysql4 (4.0.30-Y2106-local, /opt/mysql)
build_spec opt-mysql4 <<'SPEC'
%global debug_package %{nil}
%define __os_install_post %{nil}
Name:           opt-mysql4
Version:        4.0.30
Release:        Y2106.local%{?dist}
Summary:        MySQL 4.0.30-Y2106-local (unsigned 32-bit TIMESTAMP up to 2106-02-07 UTC)
License:        GPLv2
BuildRoot:      %{_tmppath}/%{name}-%{version}-%{release}-root
AutoReqProv:    no

%description
MySQL 4.0.30 installed under /opt/mysql with Y2106 unsigned 32-bit TIMESTAMP
support (up to 2106-02-07 06:28:15 UTC) and server suffix -Y2106-local.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/opt %{buildroot}/etc/ld.so.conf.d %{buildroot}/usr/share/doc/opt-mysql4
cp -a /opt/mysql %{buildroot}/opt/
echo "/opt/mysql/lib/mysql" > %{buildroot}/etc/ld.so.conf.d/opt-mysql4.conf
cp -a /usr/local/src/mysql-4.0.30-y2106-uint32-timestamp.patch %{buildroot}/usr/share/doc/opt-mysql4/

%pre
getent group mysql >/dev/null || groupadd -r mysql
getent passwd mysql >/dev/null || useradd -r -g mysql -d /var/lib/mysql -s /sbin/nologin mysql

%post
/sbin/ldconfig

%postun
/sbin/ldconfig

%clean
rm -rf %{buildroot}

%files
%defattr(-,root,root,-)
/opt/mysql
/etc/ld.so.conf.d/opt-mysql4.conf
/usr/share/doc/opt-mysql4
SPEC

# 2. local-flex
build_spec local-flex <<'SPEC'
%global debug_package %{nil}
%define __os_install_post %{nil}
Name:           local-flex
Version:        2.5.4
Release:        1%{?dist}
Summary:        Flex 2.5.4a for PHP 5.2 build
License:        BSD
BuildRoot:      %{_tmppath}/%{name}-%{version}-%{release}-root
AutoReqProv:    no

%description
Legacy flex 2.5.4a under /opt/flex.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/opt
cp -a /opt/flex %{buildroot}/opt/

%clean
rm -rf %{buildroot}

%files
%defattr(-,root,root,-)
/opt/flex
SPEC

# 3. local-re2c
build_spec local-re2c <<'SPEC'
%global debug_package %{nil}
%define __os_install_post %{nil}
Name:           local-re2c
Version:        0.16
Release:        1%{?dist}
Summary:        re2c 0.16 for PHP 5.2 build
License:        Public Domain
BuildRoot:      %{_tmppath}/%{name}-%{version}-%{release}-root
AutoReqProv:    no

%description
Legacy re2c 0.16 under /opt/re2c.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/opt
cp -a /opt/re2c %{buildroot}/opt/

%clean
rm -rf %{buildroot}

%files
%defattr(-,root,root,-)
/opt/re2c
SPEC

# 4. alt-php52 (PHP 5.2.17-SecPatched, CentOS 6 system OpenSSL 1.0.1e)
build_spec alt-php52 <<'SPEC'
%global debug_package %{nil}
%define __os_install_post %{nil}
Name:           alt-php52
Version:        5.2.17
Release:        SecPatched.local%{?dist}
Summary:        PHP 5.2.17-SecPatched (5.2.17+sec202612) with CVE backports for CentOS 6
License:        PHP
BuildRoot:      %{_tmppath}/%{name}-%{version}-%{release}-root
Provides:       alt-php = 5.2.17
Provides:       local-php = 5.2.17
Obsoletes:      local-php < 5.2.17-999
Requires:       opt-mysql4, httpd, libmcrypt, mhash, openssl, libxml2, libpng, libjpeg-turbo, freetype
AutoReqProv:    no

%description
PHP 5.2.17-SecPatched (5.2.17+sec202612) for CentOS 6 (x86_64) built against
system OpenSSL 1.0.1e and Apache 2.2.15 with 12 CVE security backport patches
(01..12) and configurable [php52_compat] allow_expired_certs (default: no).

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/usr/local %{buildroot}/usr/lib64/httpd/modules \
         %{buildroot}/etc/httpd/conf.d \
         %{buildroot}/etc/php.d %{buildroot}/usr/share/doc/alt-php52/patches
cp -a /usr/local/php %{buildroot}/usr/local/
cp -a /usr/lib64/httpd/modules/libphp5.so %{buildroot}/usr/lib64/httpd/modules/
cp -a /etc/php.ini %{buildroot}/etc/php.ini
cp -a /etc/php.d/. %{buildroot}/etc/php.d/
cp -a /etc/php52-openssl.cnf %{buildroot}/etc/php52-openssl.cnf
cp -a /etc/httpd/conf.d/php.conf %{buildroot}/etc/httpd/conf.d/php.conf
cp -a /usr/local/src/CHANGELOG.md %{buildroot}/usr/share/doc/alt-php52/CHANGELOG.md
cp -a /usr/local/src/php-5.2.17-openssl10-allow-expired-certificates.patch %{buildroot}/usr/share/doc/alt-php52/patches/
cp -a /usr/local/src/php-sec-patches/. %{buildroot}/usr/share/doc/alt-php52/patches/

%post
install -o apache -g apache -m 0770 -d /var/lib/php/session

%clean
rm -rf %{buildroot}

%files
%defattr(-,root,root,-)
/usr/local/php
/usr/lib64/httpd/modules/libphp5.so
%config(noreplace) /etc/httpd/conf.d/php.conf
%config(noreplace) /etc/php.ini
%config(noreplace) /etc/php52-openssl.cnf
/etc/php.d
/usr/share/doc/alt-php52
SPEC

# 5. local-pear
build_spec local-pear <<'SPEC'
%global debug_package %{nil}
%define __os_install_post %{nil}
Name:           local-pear
Version:        1.0
Release:        1%{?dist}
Summary:        PEAR packages (DB, Var_Dump, Log, PHP_Beautifier) for alt-php52
License:        PHP
BuildArch:      noarch
BuildRoot:      %{_tmppath}/%{name}-%{version}-%{release}-root
Requires:       alt-php52
AutoReqProv:    no

%description
Offline-installed PEAR libraries under /usr/local/pear for alt-php52.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/usr/local
cp -a /usr/local/pear %{buildroot}/usr/local/

%clean
rm -rf %{buildroot}

%files
%defattr(-,root,root,-)
/usr/local/pear
SPEC

# 6. mysql-ruby (native CentOS 6 Ruby 1.8.7)
build_spec mysql-ruby <<'SPEC'
%global debug_package %{nil}
%define __os_install_post %{nil}
Name:           mysql-ruby
Version:        2.8.2
Release:        1%{?dist}
Summary:        MySQL C extension for CentOS 6 Ruby 1.8.7
License:        Ruby
BuildRoot:      %{_tmppath}/%{name}-%{version}-%{release}-root
Requires:       ruby, opt-mysql4
AutoReqProv:    no

%description
mysql-ruby 2.8.2 built against /opt/mysql for CentOS 6 native Ruby 1.8.7.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/usr/lib64/ruby/site_ruby/1.8/x86_64-linux
cp -a /usr/lib64/ruby/site_ruby/1.8/x86_64-linux/mysql.so %{buildroot}/usr/lib64/ruby/site_ruby/1.8/x86_64-linux/

%clean
rm -rf %{buildroot}

%files
%defattr(-,root,root,-)
/usr/lib64/ruby/site_ruby/1.8/x86_64-linux/mysql.so
SPEC

# 7. ruby-dbi
build_spec ruby-dbi <<'SPEC'
%global debug_package %{nil}
%define __os_install_post %{nil}
Name:           ruby-dbi
Version:        0.1.1
Release:        1%{?dist}
Summary:        Ruby/DBI 0.1.1 with dbd_mysql for CentOS 6 Ruby 1.8.7
License:        BSD
BuildArch:      noarch
BuildRoot:      %{_tmppath}/%{name}-%{version}-%{release}-root
Requires:       ruby, mysql-ruby
AutoReqProv:    no

%description
ruby-dbi 0.1.1 for CentOS 6 native Ruby 1.8.7.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/usr/lib/ruby/site_ruby/1.8 %{buildroot}/usr/bin
cp -a /usr/lib/ruby/site_ruby/1.8/. %{buildroot}/usr/lib/ruby/site_ruby/1.8/
cp -a /usr/bin/sqlsh.rb %{buildroot}/usr/bin/

%clean
rm -rf %{buildroot}

%files
%defattr(-,root,root,-)
/usr/lib/ruby/site_ruby/1.8
/usr/bin/sqlsh.rb
SPEC

cp -a "$TOPDIR"/RPMS/*/*.rpm "$OUTDIR"/
cp -a /usr/local/php/lib/php/extensions/xdebug52.so "$OUTDIR"/xdebug52.so
ls -lh "$OUTDIR"
