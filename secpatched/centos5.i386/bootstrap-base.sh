#!/bin/bash
# Bootstrap a pure 32-bit CentOS 5.11 (i386) Docker base image (`centos511-i386:base`)
# from official `centos:5.11` using IIJ CentOS 5.11 Vault & EPEL 5 i386 mirrors.
#
# Requires an x86_64 Linux kernel with IA32 emulation (e.g. x86_64 host or Colima QEMU x86_64).
set -euo pipefail

DOCKER_CMD="${DOCKER_CMD:-docker}"

$DOCKER_CMD rm -f tmp-c5-i386-boot tmp-c5-setarch 2>/dev/null || true

$DOCKER_CMD run --name tmp-c5-i386-boot centos:5.11 bash -eu -c '
cat >/tmp/yum-i386.conf <<EOF
[main]
cachedir=/var/cache/yum-i386
keepcache=0
debuglevel=2
exactarch=0
obsoletes=1
gpgcheck=0
plugins=0
reposdir=/dev/null

[base]
name=CentOS-5.11 - Base (i386)
baseurl=http://ftp.iij.ad.jp/pub/linux/centos-vault/5.11/os/i386/
enabled=1
gpgcheck=0

[updates]
name=CentOS-5.11 - Updates (i386)
baseurl=http://ftp.iij.ad.jp/pub/linux/centos-vault/5.11/updates/i386/
enabled=1
gpgcheck=0

[extras]
name=CentOS-5.11 - Extras (i386)
baseurl=http://ftp.iij.ad.jp/pub/linux/centos-vault/5.11/extras/i386/
enabled=1
gpgcheck=0
EOF

mkdir -p /sysroot/var/lib/rpm /sysroot/etc /sysroot/dev /sysroot/proc /sysroot/sys
rpm --root /sysroot --initdb
yum -c /tmp/yum-i386.conf --installroot=/sysroot -y install \
  centos-release.i386 bash.i386 coreutils.i386 glibc.i686 yum.noarch rpm.i386 \
  util-linux.i386 setarch.i386 shadow-utils.i386 sed.i386 gawk.i386 grep.i386 \
  findutils.i386 tar.i386 gzip.i386 bzip2.i386 which.i386 file.i386 diffutils.i386 \
  patch.i386 procps.i386 net-tools.i386

rm -f /sysroot/etc/yum.repos.d/*.repo
cat >/sysroot/etc/yum.repos.d/CentOS-Base.repo <<EOF
[base]
name=CentOS-5.11 - Base (i386)
baseurl=http://ftp.iij.ad.jp/pub/linux/centos-vault/5.11/os/i386/
enabled=1
gpgcheck=0

[updates]
name=CentOS-5.11 - Updates (i386)
baseurl=http://ftp.iij.ad.jp/pub/linux/centos-vault/5.11/updates/i386/
enabled=1
gpgcheck=0

[extras]
name=CentOS-5.11 - Extras (i386)
baseurl=http://ftp.iij.ad.jp/pub/linux/centos-vault/5.11/extras/i386/
enabled=1
gpgcheck=0

[epel]
name=EPEL 5 Archive (i386)
baseurl=http://ftp.iij.ad.jp/pub/linux/fedora/archive/epel/5/i386/
enabled=1
gpgcheck=0
EOF
echo "i686-redhat-linux" >/sysroot/etc/rpm/platform
yum -c /tmp/yum-i386.conf --installroot=/sysroot clean all
rm -rf /sysroot/var/cache/yum/*
'

$DOCKER_CMD cp tmp-c5-i386-boot:/sysroot/. - | $DOCKER_CMD import - centos511-i386:raw
$DOCKER_CMD rm -f tmp-c5-i386-boot

$DOCKER_CMD run --name tmp-c5-setarch centos511-i386:raw /bin/bash -eu -c '
  rm -f /var/lib/rpm/__db.*
  rpm --rebuilddb
  /usr/bin/linux32 /bin/bash -c "uname -m; cat /etc/redhat-release; file /bin/bash; rpm -q glibc openssl"
'
$DOCKER_CMD commit --change 'ENTRYPOINT ["/usr/bin/linux32"]' --change 'CMD ["/bin/bash"]' tmp-c5-setarch centos511-i386:base
$DOCKER_CMD rm -f tmp-c5-setarch
$DOCKER_CMD rmi centos511-i386:raw
echo "Ready: centos511-i386:base"
