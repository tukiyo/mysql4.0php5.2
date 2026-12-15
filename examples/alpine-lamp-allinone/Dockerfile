# Alpine Linux 3.25 (x86_64) All-in-One LAMP Sample
#   1 container running:
#     - Apache HTTP Server 2.2.34-SecPatched (/opt/httpd22)
#     - PHP 5.2.17-SecPatched (non-ZTS + PEAR::DB)
#     - MySQL 4.0.30-Y2106-local (/opt/mysql40)
#     - Isolated OpenSSL 3.5.x allowing expired certs (/opt/openssl-allow-expired, httpd only)
#     - Postfix (null-client SMTP relay forwarding via SMTP_RELAYHOST)
#     - BusyBox crond + logrotate + OpenSSH sshd + supervisord (PID 1)
#     - Non-root SSH user (UID/GID 1000) with root-only edit permissions via sudo / su -
#     - Admin CLI tools: screen, git, tig, rsync, mutt, nkf (2.1.5)
#
# Build from repository root (requires apk.alpine3.25.x86_64/ and apk.alpine3.25-httpd22.x86_64/):
#   docker build --platform linux/amd64 -f examples/alpine-lamp-allinone/Dockerfile \
#     -t alpine325-lamp-allinone:latest .
ARG BASE_IMAGE=alpine:3.25

# Stage 1: Build nkf 2.1.5 cleanly without keeping gcc in the final runtime image
FROM ${BASE_IMAGE} AS nkf-builder
RUN apk add --no-cache gcc musl-dev make
COPY files/nkf-2.1.5.tar.gz /tmp/
RUN tar xzf /tmp/nkf-2.1.5.tar.gz -C /tmp \
 && cd /tmp/nkf-2.1.5 \
 && make CC=gcc CFLAGS="-O2" nkf \
 && strip nkf \
 && install -m 0755 nkf /usr/local/bin/nkf \
 && install -d /usr/local/share/man/man1 \
 && install -m 0644 nkf.1 /usr/local/share/man/man1/nkf.1

# Stage 2: Runtime All-in-One LAMP image
FROM ${BASE_IMAGE}

ENV TZ=Asia/Tokyo \
    LANG=ja_JP.UTF-8 \
    LC_ALL=ja_JP.UTF-8 \
    MUSL_LOCPATH=/usr/share/i18n/locales/musl \
    ALLOW_EXPIRED_CERTS=1 \
    SSH_USER=appuser \
    SSH_UID=1000 \
    SSH_GID=1000 \
    SSH_PORT=22 \
    ENFORCE_ROOT_OWNERSHIP=1 \
    SMTP_RELAYHOST="" \
    SMTP_MYHOSTNAME="" \
    SMTP_MYORIGIN="" \
    SMTP_AUTH_USER="" \
    SMTP_AUTH_PASS=""

# 1. Runtime packages + supervisord + logrotate + openssh-server + postfix + CLI tools
RUN apk add --no-cache \
      bash tzdata musl-locales musl-locales-lang supervisor logrotate curl ca-certificates \
      openssh-server sudo shadow \
      postfix cyrus-sasl cyrus-sasl-login \
      screen git tig rsync mutt \
      apr apr-util expat zlib openssl \
      libxml2 libpng libjpeg-turbo freetype libmcrypt \
      ncurses-libs libstdc++ libgcc \
 && cp /usr/share/zoneinfo/Asia/Tokyo /etc/localtime \
 && echo "Asia/Tokyo" > /etc/timezone \
 && printf 'export TZ=Asia/Tokyo\nexport LANG=ja_JP.UTF-8\nexport LC_ALL=ja_JP.UTF-8\nexport MUSL_LOCPATH=/usr/share/i18n/locales/musl\n' > /etc/profile.d/99-ja-jst.sh \
 && chmod 0644 /etc/profile.d/99-ja-jst.sh \
 && printf 'TZ=Asia/Tokyo\nLANG=ja_JP.UTF-8\nLC_ALL=ja_JP.UTF-8\nMUSL_LOCPATH=/usr/share/i18n/locales/musl\n' > /etc/environment \
 && cat /etc/profile.d/99-ja-jst.sh >> /etc/bash/bashrc \
 && mkdir -p /var/run/sshd /etc/ssh/sshd_config.d \
 && echo "%wheel ALL=(ALL:ALL) ALL" > /etc/sudoers.d/wheel \
 && chmod 0440 /etc/sudoers.d/wheel

# Copy compiled nkf 2.1.5 binary & manpage
COPY --from=nkf-builder /usr/local/bin/nkf /usr/local/bin/nkf
COPY --from=nkf-builder /usr/local/share/man/man1/nkf.1 /usr/local/share/man/man1/nkf.1

# 2. Install local SecPatched APKs (Apache 2.2.34 + PHP 5.2.17 + MySQL 4.0.30 + isolated OpenSSL)
COPY apk.alpine3.25.x86_64/opt-mhash-*.apk \
     apk.alpine3.25.x86_64/opt-mysql4-*.apk \
     apk.alpine3.25.x86_64/opt-openssl-allow-expired-*.apk \
     apk.alpine3.25.x86_64/local-pear-*.apk \
     apk.alpine3.25-httpd22.x86_64/opt-httpd22-*.apk \
     apk.alpine3.25-httpd22.x86_64/local-php-httpd22-*.apk \
     /tmp/apks/

RUN apk add --no-cache --allow-untrusted \
      /tmp/apks/opt-mhash-*.apk \
      /tmp/apks/opt-mysql4-*.apk \
      /tmp/apks/opt-openssl-allow-expired-*.apk \
      /tmp/apks/opt-httpd22-*.apk \
      /tmp/apks/local-php-httpd22-*.apk \
      /tmp/apks/local-pear-*.apk \
 && rm -rf /tmp/apks

# 3. Prepare directories & sample configs
RUN mkdir -p \
      /var/www/html /var/www/cron \
      /usr/share/lamp-defaults/html /usr/share/lamp-defaults/cron \
      /etc/ssh/host_keys \
      /var/log/httpd /var/log/mysql /var/log/sshd /var/log/mail /var/log/supervisor \
      /var/lib/mysql /var/run/mysqld /var/lib/php/session \
      /opt/httpd22/conf.d \
 && chown -R mysql:mysql /var/lib/mysql /var/run/mysqld /var/log/mysql \
 && chown -R apache:apache /var/lib/php/session \
 && touch /var/log/php_errors.log /var/log/cron.log /var/log/sshd/sshd.log /var/log/mail/postfix.log \
 && chown apache:apache /var/log/php_errors.log \
 && chown postfix:postfix /var/log/mail /var/log/mail/postfix.log

COPY examples/alpine-lamp-allinone/conf/httpd.conf       /opt/httpd22/conf/httpd.conf
COPY examples/alpine-lamp-allinone/conf/conf.d/          /opt/httpd22/conf.d/
COPY examples/alpine-lamp-allinone/conf/my.cnf           /etc/my.cnf
COPY examples/alpine-lamp-allinone/conf/php.ini          /etc/php.ini
COPY examples/alpine-lamp-allinone/conf/php.d/custom.ini /etc/php.d/custom.ini
COPY examples/alpine-lamp-allinone/conf/logrotate-lamp   /etc/logrotate.d/lamp
COPY examples/alpine-lamp-allinone/conf/crontab-root     /etc/crontabs/root
COPY examples/alpine-lamp-allinone/conf/sshd_config      /etc/ssh/sshd_config
COPY examples/alpine-lamp-allinone/conf/postfix-main.cf  /etc/postfix/main.cf
COPY examples/alpine-lamp-allinone/supervisord.conf      /etc/supervisord.conf
COPY examples/alpine-lamp-allinone/entrypoint.sh         /usr/local/bin/entrypoint.sh
COPY examples/alpine-lamp-allinone/app/index.php         /usr/share/lamp-defaults/html/index.php
COPY examples/alpine-lamp-allinone/app/sample_batch.php  /usr/share/lamp-defaults/cron/sample_batch.php
COPY examples/alpine-lamp-allinone/app/index.php         /var/www/html/index.php
COPY examples/alpine-lamp-allinone/app/sample_batch.php  /var/www/cron/sample_batch.php

# Enforce root-only write permissions on configs & web files (UID 1000 user can read, must sudo/su to edit)
RUN chmod 0755 /usr/local/bin/entrypoint.sh \
 && chmod 0644 /etc/logrotate.d/lamp /etc/ssh/sshd_config /etc/postfix/main.cf \
 && chmod 0600 /etc/crontabs/root \
 && chown -R root:root /var/www/html /var/www/cron /opt/httpd22/conf /opt/httpd22/conf.d /etc/my.cnf /etc/php.ini /etc/php.d /etc/postfix/main.cf \
 && find /var/www/html /var/www/cron /opt/httpd22/conf /opt/httpd22/conf.d /etc/php.d -type d -exec chmod 0755 {} \; \
 && find /var/www/html /var/www/cron /opt/httpd22/conf /opt/httpd22/conf.d /etc/php.d -type f -exec chmod 0644 {} \; \
 && chmod 0644 /etc/my.cnf /etc/php.ini

EXPOSE 22 80 443

VOLUME ["/var/lib/mysql", "/var/log/httpd", "/var/log/mysql", "/var/log/sshd", "/var/log/mail"]

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["/usr/bin/supervisord", "-n", "-c", "/etc/supervisord.conf"]
