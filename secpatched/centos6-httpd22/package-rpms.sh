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

# 1. opt-httpd22-2.2.34-1.sec202612.el6.x86_64.rpm
build_spec opt-httpd22 <<'SPEC'
%global debug_package %{nil}
%define __os_install_post %{nil}
Name:           opt-httpd22
Version:        2.2.34
Release:        1.sec202612%{?dist}
Summary:        Apache HTTP Server 2.2.34-SecPatched (post-EOL CVE backports 01..12) under /opt/httpd22
License:        ASL 2.0
BuildRoot:      %{_tmppath}/%{name}-%{version}-%{release}-root
AutoReqProv:    no
Requires:       glibc, apr, apr-util, expat, zlib, openssl, shadow-utils

%description
Apache HTTP Server 2.2.34-SecPatched (2.2.34+sec202612) installed isolated under
/opt/httpd22 for CentOS 6 (x86_64).
- Statically linked against PCRE 8.45 (isolated from OS pcre 7.8)
- Links stock CentOS 6 OpenSSL 1.0.1e (directly compatible with
  files.centos6/allow_expired_certificates/openssl-1.0.1e-58/)
- Backports 12 post-EOL security fixes (CVE-2017-9798 through CVE-2025-49812)
- Does NOT conflict with OS httpd 2.2.15 packages.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/opt \
         %{buildroot}/etc/rc.d/init.d \
         %{buildroot}/usr/share/doc/opt-httpd22/patches/security
cp -a /opt/httpd22 %{buildroot}/opt/
rm -f %{buildroot}/opt/httpd22/modules/libphp5.so
cp -a /usr/local/src/httpd22-patches/README.md %{buildroot}/usr/share/doc/opt-httpd22/README.patches.md
cp -a /usr/local/src/httpd22-patches/security/. %{buildroot}/usr/share/doc/opt-httpd22/patches/security/

cat <<'INIT' > %{buildroot}/etc/rc.d/init.d/opt-httpd22
#!/bin/bash
#
# opt-httpd22   Startup script for Apache HTTP Server 2.2.34-SecPatched (/opt/httpd22)
#
# chkconfig: - 85 15
# description: Apache HTTP Server 2.2.34-SecPatched isolated under /opt/httpd22
# processname: httpd
# pidfile: /opt/httpd22/logs/httpd.pid

. /etc/rc.d/init.d/functions

httpd=/opt/httpd22/bin/httpd
pidfile=/opt/httpd22/logs/httpd.pid
lockfile=/var/lock/subsys/opt-httpd22
[ -f /etc/sysconfig/opt-httpd22 ] && . /etc/sysconfig/opt-httpd22

start() {
    echo -n $"Starting opt-httpd22: "
    daemon --pidfile=${pidfile} $httpd $OPTIONS
    RETVAL=$?
    echo
    [ $RETVAL = 0 ] && touch ${lockfile}
    return $RETVAL
}

stop() {
    echo -n $"Stopping opt-httpd22: "
    killproc -p ${pidfile} -d 10 $httpd
    RETVAL=$?
    echo
    [ $RETVAL = 0 ] && rm -f ${lockfile} ${pidfile}
    return $RETVAL
}

reload() {
    echo -n $"Reloading opt-httpd22: "
    if ! $httpd $OPTIONS -t >&/dev/null; then
        RETVAL=6
        echo $"not reloading due to configuration syntax error"
        failure $"not reloading opt-httpd22 due to configuration syntax error"
    else
        $httpd $OPTIONS -k graceful
        RETVAL=$?
    fi
    echo
    return $RETVAL
}

case "$1" in
  start)        start ;;
  stop)         stop ;;
  status)       status -p ${pidfile} $httpd; RETVAL=$? ;;
  restart)      stop; start ;;
  reload|graceful) reload ;;
  configtest)   $httpd $OPTIONS -t; RETVAL=$? ;;
  *)            echo $"Usage: $0 {start|stop|restart|reload|graceful|status|configtest}"; RETVAL=2 ;;
esac
exit $RETVAL
INIT
chmod 0755 %{buildroot}/etc/rc.d/init.d/opt-httpd22

%pre
getent group apache >/dev/null || groupadd -r -g 48 apache 2>/dev/null || groupadd -r apache
getent passwd apache >/dev/null || useradd -r -g apache -d /opt/httpd22/htdocs -s /sbin/nologin apache 2>/dev/null || true

%clean
rm -rf %{buildroot}

%files
%defattr(-,root,root,-)
/opt/httpd22
/etc/rc.d/init.d/opt-httpd22
/usr/share/doc/opt-httpd22

%changelog
* Tue Dec 15 2026 SecPatched Maintainer <root@localhost> - 2.2.34-1.sec202612.el6
- Build Apache HTTP Server 2.2.34-SecPatched for CentOS 6 x86_64 (stock OpenSSL 1.0.1e + static PCRE 8.45)
- Apply post-EOL CVE backports 01..12 (CVE-2017-9798 through CVE-2025-49812)
- Bundle /etc/init.d/opt-httpd22 SysV init script
SPEC

# 2. local-php-httpd22-5.2.17-2.sec202612.el6.x86_64.rpm
build_spec local-php-httpd22 <<'SPEC'
%global debug_package %{nil}
%define __os_install_post %{nil}
Name:           local-php-httpd22
Version:        5.2.17
Release:        2.sec202612%{?dist}
Summary:        PHP 5.2.17-SecPatched (non-ZTS) + Apache 2.2.34 mod_php5 (/opt/httpd22/modules/libphp5.so) for CentOS 6
License:        PHP
Provides:       local-php = 5.2.17-2.sec202612%{?dist}
Requires:       opt-httpd22
BuildRoot:      %{_tmppath}/%{name}-%{version}-%{release}-root
AutoReqProv:    no

%description
PHP 5.2.17-SecPatched (5.2.17+sec202612) for CentOS 6 (x86_64) compiled against
opt-httpd22 (Apache 2.2.34-SecPatched, prefork MPM -> non-ZTS) and stock OpenSSL 1.0.1e.
Excludes all /etc/* files and PEAR CLI wrappers for clean coexistence with local-pear
and host-managed /etc/php.ini / /etc/php.d/*.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/usr/local %{buildroot}/opt/httpd22/modules \
         %{buildroot}/usr/share/doc/local-php/patches
cp -a /usr/local/php %{buildroot}/usr/local/
rm -f %{buildroot}/usr/local/php/bin/pear \
      %{buildroot}/usr/local/php/bin/peardev \
      %{buildroot}/usr/local/php/bin/pecl \
      %{buildroot}/usr/local/php/bin/php_beautifier \
      %{buildroot}/usr/local/php/bin/gen_php_doc.sh \
      %{buildroot}/usr/local/php/lib/php/extensions/xdebug52-httpd22.so
cp -a /opt/httpd22/modules/libphp5.so %{buildroot}/opt/httpd22/modules/
strip %{buildroot}/usr/local/php/bin/php
cp -a /usr/local/src/CHANGELOG.md %{buildroot}/usr/share/doc/local-php/CHANGELOG.md
cp -a /usr/local/src/php-sec-patches/. %{buildroot}/usr/share/doc/local-php/patches/

%post
getent group apache >/dev/null || groupadd -r -g 48 apache 2>/dev/null || groupadd -r apache
getent passwd apache >/dev/null || useradd -r -g apache -d /opt/httpd22/htdocs -s /sbin/nologin apache 2>/dev/null || true
install -o apache -g apache -m 0770 -d /var/lib/php/session

%clean
rm -rf %{buildroot}

%files
%defattr(-,root,root,-)
/usr/local/php
/opt/httpd22/modules/libphp5.so
/usr/share/doc/local-php

%changelog
* Tue Dec 15 2026 SecPatched Maintainer <root@localhost> - 5.2.17-2.sec202612.el6
- Build PHP 5.2.17-SecPatched (non-ZTS) for opt-httpd22 (Apache 2.2.34-SecPatched) on CentOS 6 x86_64
- Install /opt/httpd22/modules/libphp5.so (Provides: local-php = 5.2.17 for local-pear compatibility)
SPEC

cp -a "$TOPDIR"/RPMS/*/*.rpm "$OUTDIR"/
cp -a /usr/local/php/lib/php/extensions/xdebug52-httpd22.so "$OUTDIR"/xdebug52-httpd22.so
ls -lh "$OUTDIR"
