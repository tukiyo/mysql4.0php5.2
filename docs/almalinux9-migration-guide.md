# AlmaLinux 9 (`x86_64`) 段階移行ガイド（PHP 5.2 → PHP 8.4）

**AlmaLinux 9（EOL: 2032-05-31）** へ、CentOS 5/6 から **OS 移行（Phase 1: PHP 5.2）** と **PHP モダン化（Phase 2〜3: AppStream PHP 8.4）** を分けて安全に移行する手順と構成図です。

> **AlmaLinux 10 との比較・位置づけ**
> - **OS サポート期間**: 2032-05-31 まで（AlmaLinux 10 は 2035-05-31 まで）。`x86-64-v2` が標準要件のため、通常の `almalinux:9` イメージ・既存 VM 環境でそのまま動作します。
> - **EPEL 9 に `libmcrypt` / `mhash` が同梱**: `opt-libmcrypt` の自前パッケージが不要（全 9 RPM で完結）。
> - **OpenSSL 3.5.10（AlmaLinux 9.9）**: AlmaLinux 10 と同系統の OpenSSL 3.5.x のため、**Apache 2.4 (`2.4.62`) / `mod_ssl` のソースビルド不要**で隔離版 `opt-openssl-allow-expired`（`/opt/openssl-allow-expired/`）がそのまま使えます。
> - **公式 AppStream に `php:8.4` モジュールあり**: `dnf module enable php:8.4` により Remi などの外部リポジトリなしで Phase 2〜3 の PHP 8.4 移行まで同一 OS 上で完結できます（ただし `mysql40.so` は AlmaLinux 9 の `php-devel` / `phpize` でビルドして使用します）。

---

## 全体ロードマップ（AlmaLinux 9）

```text
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 0: 現行 CentOS 5 / 6 の緊急延命（任意・先行実施）                    │
│   ・local-php-5.2.17-2.sec202612 を単体 rpm -Uvh（詳細は centos5/6 ガイド）│
└─────────────────────────────────────┬──────────────────────────────────────┘
                                      │ AlmaLinux 9 へ OS 移行（アプリ無改造）
                                      ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 1: AlmaLinux 9 ＋ PHP 5.2.17-SecPatched（無改造稼働）                │
│   ・OS 標準 Apache 2.4 (2.4.62, mpm_prefork + mod_ssl)                     │
│   ・local-php + local-pear + opt-mysql4 + EPEL 9 (libmcrypt / mhash)       │
│   ・必要時のみ opt-openssl-allow-expired (/opt/openssl-allow-expired/)     │
│   ★ここで新 OS・期限切れ mTLS・MySQL 4.0 長期運用設定を安定化              │
└─────────────────────────────────────┬──────────────────────────────────────┘
                                      │ 同一 OS のまま PHP 8.4 を並行検証
                                      ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 2: AlmaLinux 9 上で AppStream php:8.4 + mysql40.so を並行検証        │
│   ・scan_php52_compat.php で既存 PHP コードを事前スキャン＆最小修正        │
│   ・AppStream php:8.4 (php-fpm) + phpize ビルドした mysql40.so + compat    │
└─────────────────────────────────────┬──────────────────────────────────────┘
                                      │ 動作確認後に PHP のみ切替
                                      ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 3: AlmaLinux 9 ＋ AppStream PHP 8.4 本番稼働（PHP 5.2 廃止）         │
│   ・Apache 2.4 (mpm_event) → php-fpm (AppStream php:8.4, Remi 不要)        │
│   ・2032-05 EOL までに次期 OS（AlmaLinux 10 等）へ移行                     │
└────────────────────────────────────────────────────────────────────────────┘
```

---

## Phase 1: AlmaLinux 9 ＋ PHP 5.2.17-SecPatched 構成図と手順

```text
[AlmaLinux 9 (x86_64)]  ── Phase 1: OS 移行完了状態 ──

  クライアント (TLS 1.0 / SHA-1 / 期限切れ CA・クライアント証明書)
     │
     ▼
  ┌──────────────────────────────────────────────────────────────────────┐
  │ OS 標準 Apache 2.4 (/usr/sbin/httpd 2.4.62, mpm_prefork)             │
  │  systemd drop-in (/etc/systemd/system/httpd.service.d/               │
  │                   10-openssl-allow-expired.conf):                    │
  │    LD_LIBRARY_PATH=/opt/openssl-allow-expired/lib64                  │
  │    OPENSSL_CONF=/opt/openssl-allow-expired/openssl.cnf               │
  │                                                                      │
  │  OS 標準 mod_ssl.so ──▶ mod_php5 (local-php-5.2.17-2.sec202612.el9)  │
  │       │                   ├── /etc/php.ini, /etc/php.d/              │
  │       │                   ├── EPEL 9 libmcrypt / mhash               │
  │       │                   ├── local-pear (/usr/local/pear)           │
  │       │                   └── opt-mysql4 (4.0.30-Y2106-local)        │
  └───────┼──────────────────────────────────────────────────────────────┘
          ▼
  /opt/openssl-allow-expired (3.5.10, httpd 専用隔離・ld.so.conf.d 非登録)

  [sshd / dnf / curl / /usr/bin/openssl] ──▶ OS 公式 openssl-libs (安全維持)
```

### 実施コマンド（Phase 1）

```bash
# 1. EPEL 9 と RPM 一式・OS 標準 Apache 2.4 / mod_ssl を導入
dnf install -y epel-release
dnf install -y --setopt=install_weak_deps=False ./rpm.almalinux9-openssl3.x86_64/*.rpm httpd mod_ssl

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

## Phase 2〜3: AlmaLinux 9 での AppStream PHP 8.4 移行

```text
[AlmaLinux 9 (x86_64)]  ── Phase 3: PHP 8.4 移行完了状態 ──

  OS 標準 Apache 2.4 (mpm_event)
    ├── OS 標準 mod_ssl.so ──▶ /opt/openssl-allow-expired (必要時のみ継続)
    └── mod_proxy_fcgi ──▶ AppStream php-fpm (dnf module enable php:8.4)
                             ├── php52_compat.php + PEAR::DB (PHP 8.4 対応版)
                             └── mysql40.so (php84-almalinux10/ext-mysql40 を
                                             AlmaLinux 9 の phpize でビルド)
                                    └──▶ opt-mysql4 (MySQL 4.0.30-Y2106-local)
```

> **注意**: `rpm.almalinux10-php84-appstream.x86_64/` 内のビルド済み `php8.4-mysql40-*.el10.x86_64.rpm` は AlmaLinux 10（glibc 2.39）向けのため、AlmaLinux 9（glibc 2.34）では **`php84-almalinux10/` のソース（`ext-mysql40/`・`compat/`・`scripts/rebuild_mysql40.sh`）を AlmaLinux 9 の `php:8.4` (`php-devel` / `phpize`) でビルド**して使用します。

1. **別検証ホスト（推奨）または `/etc/php.ini`・`/etc/php.d/` を分離した上で AppStream `php:8.4` を導入**:
   ```bash
   dnf module reset -y php
   dnf module enable -y php:8.4
   dnf install -y php-cli php-fpm php-devel php-mbstring php-gd php-xml gcc make
   ```
2. **`php84-almalinux10/` から `mysql40.so` をビルド＆互換キット配置**:
   - `php84-almalinux10/Dockerfile` と同様に、MySQL 4.0.30 の `libmysqlclient.a`（`-fPIC --without-openssl`）と `php84-almalinux10/ext-mysql40/` を `phpize` でビルドして `mysql40.so` を配置し、`php84-almalinux10/compat/`（`php52_compat.php` / `pear/` / `99-php52-compat.ini` / `scan_php52_compat.php`）を配置します。
3. **事前スキャン＆動作確認後に Phase 3 へ切替**:
   - 切替手順・切り戻し手順・SJIS 時の `internal_encoding = SJIS` 注意点は [`docs/almalinux10-migration-guide.md`](almalinux10-migration-guide.md) の Phase 2〜3 と同一です。
   - 本番切替後、不要な `local-pear` / `local-php` を `dnf remove` し、MPM を `mpm_event` へ戻します。
   - 将来の `dnf upgrade "php-*"` 後は `/usr/local/sbin/rebuild_mysql40.sh --restart` で再ビルド追従します。

---

## 関連ドキュメント

- [`secpatched/almalinux9/README.md`](../secpatched/almalinux9/README.md)
- [`docs/almalinux10-migration-guide.md`](almalinux10-migration-guide.md)
- [`docs/almalinux10-mysql4-operations.md`](almalinux10-mysql4-operations.md)
