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

# 4. local-php-5.2.17-2.sec202612 (PHP 5.2.17-SecPatched, CentOS 6 system OpenSSL 1.0.1e)
#    Surgical drop-in replacement for legacy local-php-5.2.17-1:
#    - Excludes /usr/local/php/bin/{pear,peardev,pecl,php_beautifier,gen_php_doc.sh} (owned by local-pear)
#    - Excludes /etc/php.ini, /etc/php.d/*, /etc/httpd/conf.d/* (managed externally / by Puppet)
#    - Bumps Release to 2.sec202612.el6 so plain `rpm -Uvh` upgrades cleanly from 5.2.17-1
build_spec local-php <<'SPEC'
%global debug_package %{nil}
%define __os_install_post %{nil}
Name:           local-php
Version:        5.2.17
Release:        2.sec202612%{?dist}
Summary:        PHP 5.2.17-SecPatched (5.2.17+sec202612) with CVE 01..12 backports for CentOS 6
License:        PHP
BuildRoot:      %{_tmppath}/%{name}-%{version}-%{release}-root
AutoReqProv:    no

%description
PHP 5.2.17-SecPatched (5.2.17+sec202612) for CentOS 6 (x86_64) built against
stock system OpenSSL 1.0.1e and Apache 2.2.15 with 12 CVE security backport
patches (01..12), matching the legacy CentOS 6 layout.
Excludes all /etc/* files so existing host configuration is never touched on
`rpm -Uvh`.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/usr/local %{buildroot}/usr/lib64/httpd/modules \
         %{buildroot}/usr/share/doc/local-php/patches
cp -a /usr/local/php %{buildroot}/usr/local/
# Remove PEAR CLI wrappers owned by local-pear-1.0-1 and standalone xdebug52.so
rm -f %{buildroot}/usr/local/php/bin/pear \
      %{buildroot}/usr/local/php/bin/peardev \
      %{buildroot}/usr/local/php/bin/pecl \
      %{buildroot}/usr/local/php/bin/php_beautifier \
      %{buildroot}/usr/local/php/bin/gen_php_doc.sh \
      %{buildroot}/usr/local/php/lib/php/extensions/xdebug52.so
cp -a /usr/lib64/httpd/modules/libphp5.so %{buildroot}/usr/lib64/httpd/modules/
# Match legacy checkinstall build: strip CLI binary only (keep libphp5.so and extensions/*.so unstripped)
strip %{buildroot}/usr/local/php/bin/php
cp -a /usr/local/src/CHANGELOG.md %{buildroot}/usr/share/doc/local-php/CHANGELOG.md
cp -a /usr/local/src/php-sec-patches/. %{buildroot}/usr/share/doc/local-php/patches/

%post
install -o apache -g apache -m 0770 -d /var/lib/php/session

%clean
rm -rf %{buildroot}

%files
%defattr(-,root,root,-)
/usr/local/php
/usr/lib64/httpd/modules/libphp5.so
/usr/share/doc/local-php

%changelog
* Sun Dec 13 2026 SecPatched Maintainer <root@localhost> - 5.2.17-2.sec202612
- PHP 5.2.17-SecPatched (5.2.17+sec202612) for CentOS 6 x86_64
- Backport 12 security patches (CVE-2011-4885, CVE-2006-7243, CVE-2015-4024,
  CVE-2011-1938, CVE-2013-6420, CVE-2014-3597, CVE-2011-1148,
  CVE-2026-109618/109619, CVE-2016-7478/9137, CVE-2018-7584,
  CVE-2019-9638/9639/2018-14883, CVE-2019-6977)
- Build against stock system OpenSSL 1.0.1e (no custom PHP expired-cert patch,
  matching legacy CentOS 6)
- Exclude all /etc/* files and PEAR CLI wrappers for clean drop-in rpm -Uvh
  upgrade over legacy local-php-5.2.17-1
- Strip /usr/local/php/bin/php only (matching legacy checkinstall build)
SPEC

# 5. local-pear
build_spec local-pear <<'SPEC'
%global debug_package %{nil}
%define __os_install_post %{nil}
%define _binaries_in_noarch_packages_terminate_build 0
Name:           local-pear
Version:        1.0
Release:        1%{?dist}
Summary:        PEAR packages (DB, Var_Dump, Log, PHP_Beautifier) for local-php 5.2.17
License:        PHP
BuildArch:      noarch
BuildRoot:      %{_tmppath}/%{name}-%{version}-%{release}-root
Requires:       local-php = 5.2.17
AutoReqProv:    no

%description
Offline-installed PEAR libraries under /usr/local/pear and PEAR CLI scripts
for local-php 5.2.17-SecPatched.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/usr/local %{buildroot}/usr/local/php/bin
cp -a /usr/local/pear %{buildroot}/usr/local/
for f in pear peardev pecl php_beautifier gen_php_doc.sh; do
  if [ -e "/usr/local/php/bin/$f" ]; then
    cp -a "/usr/local/php/bin/$f" %{buildroot}/usr/local/php/bin/
  fi
done
{
  echo "/usr/local/pear"
  for f in pear peardev pecl php_beautifier gen_php_doc.sh; do
    if [ -e "%{buildroot}/usr/local/php/bin/$f" ]; then
      echo "/usr/local/php/bin/$f"
    fi
  done
} > /tmp/local-pear.files

%clean
rm -rf %{buildroot}

%files -f /tmp/local-pear.files
%defattr(-,root,root,-)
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
