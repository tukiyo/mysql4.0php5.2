#!/bin/bash
set -euo pipefail

# 0a. Sync container hostname (e.g. www01.local / dev01.local) to /etc/hosts, Apache, and Postfix
CONTAINER_HOST="$(hostname)"
if ! grep -qw "${CONTAINER_HOST}" /etc/hosts 2>/dev/null; then
  printf '127.0.0.1 %s\n' "${CONTAINER_HOST}" >> /etc/hosts
fi
sed -i "s/^ServerName .*/ServerName ${CONTAINER_HOST}/" /opt/httpd22/conf/httpd.conf

# 0b. Setup UID 1000 non-root SSH user & OpenSSH host keys
SSH_USER="${SSH_USER:-appuser}"
SSH_UID="${SSH_UID:-1000}"
SSH_GID="${SSH_GID:-1000}"

if ! getent group "${SSH_GID}" >/dev/null 2>&1; then
  groupadd -g "${SSH_GID}" "${SSH_USER}"
fi
if ! id -u "${SSH_USER}" >/dev/null 2>&1; then
  useradd -m -u "${SSH_UID}" -g "${SSH_GID}" -G wheel -s /bin/bash "${SSH_USER}"
fi

# Set passwords from env (fallback sample passwords for local testing; override in production!)
SSH_PASSWORD="${SSH_PASSWORD:-changeme-user}"
ROOT_PASSWORD="${ROOT_PASSWORD:-changeme-root}"
echo "${SSH_USER}:${SSH_PASSWORD}" | chpasswd
echo "root:${ROOT_PASSWORD}" | chpasswd

# Optional SSH public key injection via env var SSH_AUTHORIZED_KEY
if [ -n "${SSH_AUTHORIZED_KEY:-}" ]; then
  USER_HOME="$(getent passwd "${SSH_USER}" | cut -d: -f6)"
  install -d -m 0700 -o "${SSH_UID}" -g "${SSH_GID}" "${USER_HOME}/.ssh"
  printf '%s\n' "${SSH_AUTHORIZED_KEY}" > "${USER_HOME}/.ssh/authorized_keys"
  chown "${SSH_UID}:${SSH_GID}" "${USER_HOME}/.ssh/authorized_keys"
  chmod 0600 "${USER_HOME}/.ssh/authorized_keys"
fi

# Configure SSH port (set e.g. SSH_PORT=2222 when using network_mode: host to avoid host sshd port 22)
SSH_PORT="${SSH_PORT:-22}"
sed -i "s/^Port .*/Port ${SSH_PORT}/" /etc/ssh/sshd_config

# Optionally disable password SSH auth when SSH_DISABLE_PASSWORD_AUTH=1
if [ "${SSH_DISABLE_PASSWORD_AUTH:-0}" = "1" ]; then
  sed -i 's/^PasswordAuthentication .*/PasswordAuthentication no/' /etc/ssh/sshd_config
fi

# Generate OpenSSH host keys under /etc/ssh/host_keys if not already present (safe for host bind mounts)
mkdir -p /var/run/sshd /etc/ssh/host_keys
chmod 0700 /etc/ssh/host_keys
for ktype in rsa ecdsa ed25519; do
  kfile="/etc/ssh/host_keys/ssh_host_${ktype}_key"
  if [ ! -f "$kfile" ]; then
    ssh-keygen -q -t "$ktype" -N "" -f "$kfile"
    chmod 0600 "$kfile"
    chmod 0644 "${kfile}.pub"
  fi
done
/usr/sbin/sshd -t

# 1. Ensure runtime directories & permissions (also handles freshly mounted host directories)
mkdir -p /var/lib/mysql /var/run/mysqld /var/log/mysql /var/log/httpd /var/log/sshd /var/log/mail /var/log/supervisor /var/lib/php/session /var/www/html /var/www/cron
chown -R mysql:mysql /var/lib/mysql /var/run/mysqld /var/log/mysql
chown -R apache:apache /var/lib/php/session
touch /var/log/php_errors.log /var/log/cron.log /var/log/sshd/sshd.log /var/log/mail/postfix.log
chown apache:apache /var/log/php_errors.log
chown postfix:postfix /var/log/mail /var/log/mail/postfix.log

# 1b. Configure Postfix null-client SMTP relay forwarding
PF_HOSTNAME="${SMTP_MYHOSTNAME:-${CONTAINER_HOST}}"
PF_ORIGIN="${SMTP_MYORIGIN:-${PF_HOSTNAME}}"
postconf -e "myhostname = ${PF_HOSTNAME}"
postconf -e "myorigin = ${PF_ORIGIN}"
if [ -n "${SMTP_RELAYHOST:-}" ]; then
  postconf -e "relayhost = ${SMTP_RELAYHOST}"
fi
if [ -n "${SMTP_AUTH_USER:-}" ] && [ -n "${SMTP_AUTH_PASS:-}" ] && [ -n "${SMTP_RELAYHOST:-}" ]; then
  PF_DBTYPE="$(postconf -h default_database_type)"
  printf '%s %s:%s\n' "${SMTP_RELAYHOST}" "${SMTP_AUTH_USER}" "${SMTP_AUTH_PASS}" > /etc/postfix/sasl_passwd
  chmod 0600 /etc/postfix/sasl_passwd
  postmap "${PF_DBTYPE}:/etc/postfix/sasl_passwd"
  postconf -e "smtp_sasl_auth_enable = yes"
  postconf -e "smtp_sasl_password_maps = ${PF_DBTYPE}:/etc/postfix/sasl_passwd"
  postconf -e "smtp_sasl_security_options = noanonymous"
fi
newaliases >/dev/null 2>&1 || true
postfix check

# Seed sample PHP files only if bind-mounted directories are empty
if [ -z "$(ls -A /var/www/html 2>/dev/null)" ] && [ -f /usr/share/lamp-defaults/html/index.php ]; then
  cp -a /usr/share/lamp-defaults/html/. /var/www/html/
fi
if [ -z "$(ls -A /var/www/cron 2>/dev/null)" ] && [ -f /usr/share/lamp-defaults/cron/sample_batch.php ]; then
  cp -a /usr/share/lamp-defaults/cron/. /var/www/cron/
fi

# Optionally enforce root:root (0755/0644) on /var/www/{html,cron} so UID 1000 user cannot edit without sudo/su
if [ "${ENFORCE_ROOT_OWNERSHIP:-1}" = "1" ]; then
  chown -R root:root /var/www/html /var/www/cron
  find /var/www/html /var/www/cron -type d -exec chmod 0755 {} \;
  find /var/www/html /var/www/cron -type f -exec chmod 0644 {} \;
fi

# 2. Initialize MySQL 4.0 data directory on first boot
if [ ! -d /var/lib/mysql/mysql ]; then
  echo "[entrypoint] Initializing MySQL 4.0.30-Y2106-local data directory..."
  /opt/mysql40/bin/mysql_install_db --defaults-file=/etc/my.cnf --datadir=/var/lib/mysql >/dev/null
  chown -R mysql:mysql /var/lib/mysql

  # Bootstrap sample database safely, then shut down cleanly before supervisord takes over
  /opt/mysql40/libexec/mysqld --defaults-file=/etc/my.cnf &
  BOOT_PID=$!
  for i in $(seq 1 30); do
    if /opt/mysql40/bin/mysqladmin --defaults-file=/etc/my.cnf ping >/dev/null 2>&1; then
      break
    fi
    sleep 1
  done
  /opt/mysql40/bin/mysql --defaults-file=/etc/my.cnf -u root -e "
    CREATE DATABASE IF NOT EXISTS sampledb;
    USE sampledb;
    CREATE TABLE IF NOT EXISTS health (id INT PRIMARY KEY, updated_at TIMESTAMP(14));
    REPLACE INTO health VALUES (1, '20991231235959');
  "
  /opt/mysql40/bin/mysqladmin --defaults-file=/etc/my.cnf -u root shutdown
  wait "$BOOT_PID" || true
  echo "[entrypoint] MySQL 4.0 bootstrap complete."
fi

# Compatibility symlink for apps expecting /tmp/mysql.sock
ln -sfn /var/run/mysqld/mysqld.sock /tmp/mysql.sock

# 3. Generate httpd wrapper respecting ALLOW_EXPIRED_CERTS=1|0
#    Only opt-httpd22 receives LD_LIBRARY_PATH + OPENSSL_CONF; OS tools & cron remain untouched.
cat > /usr/local/bin/run-httpd22.sh <<'WRAP'
#!/bin/bash
set -euo pipefail
rm -f /opt/httpd22/logs/httpd.pid
if [ "${ALLOW_EXPIRED_CERTS:-1}" = "1" ]; then
  export LD_LIBRARY_PATH="/opt/openssl-allow-expired/lib"
  export OPENSSL_CONF="/opt/openssl-allow-expired/openssl.cnf"
fi
exec /opt/httpd22/bin/httpd -D FOREGROUND
WRAP
chmod 0755 /usr/local/bin/run-httpd22.sh

# Validate Apache 2.2 config before starting supervisord
if [ "${ALLOW_EXPIRED_CERTS:-1}" = "1" ]; then
  LD_LIBRARY_PATH="/opt/openssl-allow-expired/lib" \
  OPENSSL_CONF="/opt/openssl-allow-expired/openssl.cnf" \
    /opt/httpd22/bin/httpd -t
else
  /opt/httpd22/bin/httpd -t
fi

exec "$@"
