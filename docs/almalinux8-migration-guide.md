# AlmaLinux 8 (`x86_64`) 段階移行ガイド（PHP 5.2 延命・次期 OS 移行）

**AlmaLinux 8（EOL: 2029-05-31）** へ、CentOS 5/6 から **無改造で PHP 5.2.17-SecPatched + MySQL 4.0.30-Y2106-local を移行・安定稼働させる手順と構成図** です。

> **AlmaLinux 9 / 10 との比較・位置づけ**
> - **OpenSSL 1.1.1k ベース**: OS 標準が OpenSSL 1.1.1k のため、OpenSSL 3.x 固有のプロバイダ変更（`legacy` / `rh-allow-sha1-signatures`）がなく、旧環境（CentOS 6/7）からの TLS 挙動差が最も小さい構成です。
> - **隔離版 `opt-openssl-allow-expired`（1.1.1k）対応**: 旧 `archive/` 時代の「システム `openssl` RPM を差し替える方式」ではなく、AlmaLinux 9 / 10 と統一した **`/opt/openssl-allow-expired/` 隔離＋httpd systemd drop-in 方式** を採用しています。OS 標準の `openssl-libs` を汚さず、`dnf upgrade` にも耐えられます。
> - **EPEL 8 に `libmcrypt` / `mhash` が同梱**: `opt-libmcrypt` の自前パッケージが不要（全 9 RPM で完結）。
> - **公式 AppStream の PHP は最大 `php:8.2` まで**: AlmaLinux 8 公式 AppStream の PHP モジュールは `7.2` / `7.3` / `7.4` / `8.0` / `8.2` まで（`8.4` なし）のため、**PHP 8.4 への段階移行まで見据える場合は、新規構築なら AlmaLinux 9（EOL 2032-05）または AlmaLinux 10（EOL 2035-05）の採用を推奨**します。既に AlmaLinux 8 基盤が運用標準として存在する場合に本構成を利用してください。

---

## 全体ロードマップ（AlmaLinux 8）

```text
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 0: 現行 CentOS 5 / 6 の緊急延命（任意・先行実施）                    │
│   ・local-php-5.2.17-2.sec202612 を単体 rpm -Uvh（詳細は centos5/6 ガイド）│
└─────────────────────────────────────┬──────────────────────────────────────┘
                                      │ AlmaLinux 8 へ OS 移行（アプリ無改造）
                                      ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 1: AlmaLinux 8 ＋ PHP 5.2.17-SecPatched（無改造稼働）                │
│   ・OS 標準 Apache 2.4 (2.4.37, mpm_prefork + mod_ssl)                     │
│   ・local-php + local-pear + opt-mysql4 + EPEL 8 (libmcrypt / mhash)       │
│   ・必要時のみ opt-openssl-allow-expired (1.1.1k, /opt/openssl-allow-expired/) │
│   ★ここで CentOS 5/6 から脱出し、期限切れ mTLS・MySQL 4.0 を安定稼働       │
└─────────────────────────────────────┬──────────────────────────────────────┘
                                      │ 2029-05 EOL に向けてモダン化
                                      ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 2〜3（将来の次期移行）: AlmaLinux 9 または AlmaLinux 10 ＋ PHP 8.4   │
│   ・AppStream PHP 8.4 + mysql40.so + php52_compat へ移行                   │
│   ・詳細は docs/almalinux9-migration-guide.md / almalinux10-migration-guide.md │
└────────────────────────────────────────────────────────────────────────────┘
```

---

## Phase 1: AlmaLinux 8 ＋ PHP 5.2.17-SecPatched 構成図と手順

```text
[AlmaLinux 8 (x86_64)]  ── Phase 1: OS 移行完了状態 ──

  クライアント (TLS 1.0 / SHA-1 / 期限切れ CA・クライアント証明書)
     │
     ▼
  ┌──────────────────────────────────────────────────────────────────────┐
  │ OS 標準 Apache 2.4 (/usr/sbin/httpd 2.4.37, mpm_prefork)             │
  │  systemd drop-in (/etc/systemd/system/httpd.service.d/               │
  │                   10-openssl-allow-expired.conf):                    │
  │    LD_LIBRARY_PATH=/opt/openssl-allow-expired/lib64                  │
  │    OPENSSL_CONF=/opt/openssl-allow-expired/openssl.cnf               │
  │                                                                      │
  │  OS 標準 mod_ssl.so ──▶ mod_php5 (local-php-5.2.17-2.sec202612.el8)  │
  │       │                   ├── /etc/php.ini, /etc/php.d/              │
  │       │                   ├── EPEL 8 libmcrypt / mhash               │
  │       │                   ├── local-pear (/usr/local/pear)           │
  │       │                   └── opt-mysql4 (4.0.30-Y2106-local)        │
  └───────┼──────────────────────────────────────────────────────────────┘
          ▼
  /opt/openssl-allow-expired (1.1.1k, httpd 専用隔離・ld.so.conf.d 非登録)

  [sshd / dnf / curl / /usr/bin/openssl] ──▶ OS 公式 openssl-libs (安全維持)
```

### 実施コマンド（Phase 1）

```bash
# 1. EPEL 8 と RPM 一式・OS 標準 Apache 2.4 / mod_ssl を導入
dnf install -y epel-release
dnf install -y --setopt=install_weak_deps=False ./rpm.almalinux8-secpatched.x86_64/*.rpm httpd mod_ssl

# 2. PHP / Apache 設定サンプルを配置し、MPM を prefork へ切替
cp -a /usr/share/doc/local-php/etc-samples/php.ini /etc/php.ini
cp -a /usr/share/doc/local-php/etc-samples/php.d /etc/
cp -a /usr/share/doc/local-php/etc-samples/httpd/conf.d/php.conf /etc/httpd/conf.d/
cp -a /usr/share/doc/local-php/etc-samples/httpd/conf.modules.d/10-php52.conf /etc/httpd/conf.modules.d/
sed -i 's/^LoadModule mpm_event_module/#LoadModule mpm_event_module/; s/^#LoadModule mpm_prefork_module/LoadModule mpm_prefork_module/' /etc/httpd/conf.modules.d/00-mpm.conf

# 3. 期限切れ証明書・SHA-1・TLS 1.0 が必要な場合のみ httpd drop-in を有効化
mkdir -p /etc/systemd/system/httpd.service.d
cp /usr/share/doc/opt-openssl-allow-expired/httpd-openssl-allow-expired.conf.example \
   /etc/systemd/system/httpd.service.d/10-openssl-allow-expired.conf
systemctl daemon-reload
systemctl enable --now httpd
```

- VirtualHost 側（`<VirtualHost *:443>`）には以下を指定します：
  ```apache
  SSLEngine on
  SSLProtocol all
  SSLCipherSuite DEFAULT:@SECLEVEL=0
  ```
- **注意点（`mod_http2` の警告）**: AlmaLinux 8 の `httpd` は既定で `mod_http2` が読み込まれるため、`mpm_prefork` 起動時に `AH10034: The mpm module (prefork.c) is not supported by mod_http2` の警告がログに出ます（HTTP/1.1 で正常稼働するため実害はありませんが、気になる場合は `/etc/httpd/conf.modules.d/10-h2.conf` をコメントアウトしてください）。
- MySQL 4.0 を同居運用する場合は [`docs/almalinux10-mysql4-operations.md`](almalinux10-mysql4-operations.md) と同様に `thread_cache >= 64`・`MALLOC_ARENA_MAX=4`・`LimitNOFILE=65536` を設定してください。
- 確認コマンド：
  ```bash
  /usr/local/php/bin/php -v
  /usr/bin/openssl verify -CAfile /path/to/ca.crt /path/to/server.crt               # 失敗（OS本体は無影響）
  OPENSSL_CONF=/opt/openssl-allow-expired/openssl.cnf \
    /opt/openssl-allow-expired/bin/openssl verify -CAfile /path/to/ca.crt /path/to/server.crt  # : OK
  sudo grep -E 'lib(ssl|crypto)' /proc/$(pgrep -o httpd)/maps | awk '{print $6}' | sort -u
  ```

---

## 関連ドキュメント

- [`secpatched/almalinux8/README.md`](../secpatched/almalinux8/README.md)
- [`docs/almalinux9-migration-guide.md`](almalinux9-migration-guide.md)
- [`docs/almalinux10-migration-guide.md`](almalinux10-migration-guide.md)
- [`docs/almalinux10-mysql4-operations.md`](almalinux10-mysql4-operations.md)
