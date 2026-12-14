# Alpine Linux (`x86_64` / `aarch64`) 段階移行・コンテナ運用ガイド（PHP 5.2 → PHP 8.4）

超軽量な **Alpine Linux（musl libc、3.25+、`x86_64` / `aarch64` 両対応）** へ、CentOS 5/6 から **コンテナ化・OS 移行（Phase 1: PHP 5.2）** と **PHP モダン化（Phase 2〜3: 公式 `php84`）** を分けて移行・運用する手順と構成図です。

> **他ディストリビューション（AlmaLinux / Amazon Linux）との違い**
> - **パッケージ形式**: RPM ではなく Alpine ネイティブの **`.apk` パッケージ**（全 10 `.apk` + `xdebug52.so`）を生成します。
> - **1 つの `Dockerfile` で `x86_64` / `aarch64` 両対応**: `uname -m` に応じて OpenSSL ターゲットと `abuild` アーキテクチャを自動切替します。
> - **純粋な OpenSSL 3.5.x + Apache 2.4 (`mpm_prefork` 既定)**: Alpine の `apache2` は既定で `mpm_prefork` が有効かつ `apache2-ssl`（`mod_ssl.so`）はアップストリーム OpenSSL 3.5.10 リンクのため、**Apache / `mod_ssl` のソースビルド不要**で `/opt/openssl-allow-expired/` 隔離方式が動作します（RHEL 独自の `rh-allow-sha1-signatures` は不要で [`patches/openssl/opt-openssl3-generic-allow-expired.cnf`](../patches/openssl/opt-openssl3-generic-allow-expired.cnf) を使用）。
> - **公式 `community` リポジトリに `php84` / `php85` 同梱**: Phase 2〜3 の PHP 8.4 移行でも外部リポジトリ不要です（`mysql40.so` は Alpine の `php84-dev` / `phpize84` でビルドして使用）。

---

## 全体ロードマップ（Alpine Linux）

```text
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 0: 現行 CentOS 5 / 6 の緊急延命（任意・先行実施）                    │
│   ・local-php-5.2.17-2.sec202612 を単体 rpm -Uvh（詳細は centos5/6 ガイド）│
└─────────────────────────────────────┬──────────────────────────────────────┘
                                      │ Alpine Linux（コンテナ / VM）へ移行（アプリ無改造）
                                      ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 1: Alpine Linux ＋ PHP 5.2.17-SecPatched（無改造稼働）               │
│   ・OS 標準 Apache 2.4 (2.4.72, mpm_prefork + apache2-ssl)                 │
│   ・local-php + local-pear + opt-mhash + opt-mysql4 + OS libmcrypt         │
│   ・必要時のみ opt-openssl-allow-expired (/opt/openssl-allow-expired/)     │
│   ★ここでコンテナ化・期限切れ mTLS・MySQL 4.0 (musl) 運用を安定化          │
└─────────────────────────────────────┬──────────────────────────────────────┘
                                      │ 同一 OS のまま PHP 8.4 を並行検証
                                      ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 2: Alpine Linux 上で公式 php84-fpm + mysql40.so を並行検証           │
│   ・scan_php52_compat.php で既存 PHP コードを事前スキャン＆最小修正        │
│   ・Alpine 公式 php84-fpm + phpize84 ビルドした mysql40.so + php52_compat  │
└─────────────────────────────────────┬──────────────────────────────────────┘
                                      │ 動作確認後に PHP のみ切替
                                      ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 3: Alpine Linux ＋ 公式 PHP 8.4 本番稼働（PHP 5.2 廃止）             │
│   ・Apache 2.4 (mpm_event) → php84-fpm (軽量コンテナに最適)                │
└────────────────────────────────────────────────────────────────────────────┘
```

---

## Phase 1: Alpine Linux ＋ PHP 5.2.17-SecPatched 構成図と手順

```text
[Alpine Linux 3.25+ (x86_64 / aarch64, musl libc)]  ── Phase 1 ──

  クライアント (TLS 1.0 / SHA-1 / 期限切れ CA・クライアント証明書)
     │
     ▼
  ┌──────────────────────────────────────────────────────────────────────┐
  │ OS 標準 Apache 2.4 (/usr/sbin/httpd 2.4.72, mpm_prefork 既定)        │
  │  OpenRC (/etc/conf.d/apache2) またはコンテナ起動環境変数:            │
  │    LD_LIBRARY_PATH=/opt/openssl-allow-expired/lib                    │
  │    OPENSSL_CONF=/opt/openssl-allow-expired/openssl.cnf               │
  │                                                                      │
  │  OS 標準 mod_ssl.so ──▶ mod_php5 (local-php-5.2.17-r2.apk)           │
  │       │                   ├── /etc/php.ini, /etc/php.d/              │
  │       │                   ├── OS libmcrypt + opt-mhash (/opt/mhash)  │
  │       │                   ├── local-pear (/usr/local/pear)           │
  │       │                   └── opt-mysql4 (4.0.30-Y2106-local, RPATH) │
  └───────┼──────────────────────────────────────────────────────────────┘
          ▼
  /opt/openssl-allow-expired (3.5.10, httpd 専用隔離・ld-musl-*.path 非登録)

  [apk / sshd / curl / /usr/bin/openssl] ──▶ OS 公式 libssl3 / libcrypto3 (安全維持)
```

### 実施コマンド（Phase 1）

```bash
# 1. OS 標準の依存パッケージとビルド済み .apk 一式を導入
apk add --no-cache apache2 apache2-ssl openssl libmcrypt libxml2 libpng libjpeg-turbo freetype ncurses-libs zlib libstdc++
apk add --allow-untrusted ./apk.alpine3.25.<arch>/*.apk

# 2. PHP / Apache 設定サンプルを配置（既存 /etc/* 管理済みの場合は不要）
cp -a /usr/share/doc/local-php/etc-samples/php.ini /etc/php.ini
cp -a /usr/share/doc/local-php/etc-samples/php.d /etc/
cp -a /usr/share/doc/local-php/etc-samples/apache2/conf.d/php.conf /etc/apache2/conf.d/
cp -a /usr/share/doc/local-php/etc-samples/apache2/conf.d/10-php52.conf /etc/apache2/conf.d/
```

### 期限切れ証明書・SHA-1・TLS 1.0 を `httpd` のみへ有効化

- **Docker / コンテナ運用の場合**:
  ```bash
  LD_LIBRARY_PATH=/opt/openssl-allow-expired/lib \
  OPENSSL_CONF=/opt/openssl-allow-expired/openssl.cnf \
    httpd -DFOREGROUND
  ```
- **OpenRC（VM / ベアメタル）の場合**: `/etc/conf.d/apache2` に追記して `rc-service apache2 restart`：
  ```sh
  export LD_LIBRARY_PATH="/opt/openssl-allow-expired/lib"
  export OPENSSL_CONF="/opt/openssl-allow-expired/openssl.cnf"
  ```
- VirtualHost 側（`<VirtualHost *:443>`）には以下を指定します：
  ```apache
  SSLEngine on
  SSLProtocol all
  SSLCipherSuite DEFAULT:@SECLEVEL=0
  ```

### Alpine / musl libc 固有の運用注意点

1. **`/etc/my.cnf` の `!includedir` に注意**: Alpine のパッケージが配置する `/etc/my.cnf` には `!includedir /etc/my.cnf.d` が含まれる場合があり、MySQL 4.0 は `!includedir` ディレクティブ未対応のため起動時にエラーになります。MySQL 4.0 を動かす際は **`--defaults-file=/etc/my.cnf.mysql40`** を指定するか、`/etc/my.cnf` を MySQL 4.0 用の設定ファイル（`/etc/my.cnf.example-40` ベース）へ差し替えてください。
2. **musl のスレッドスタックサイズ**: musl libc は既定の pthread スタックサイズが 128 KB と小さいため、MySQL 4.0 の `my.cnf`（`[mysqld]`）では **`thread_stack = 256K`** 以上および **`thread_cache >= 64`** を明示してください。
3. **共有ライブラリの RPATH 隔離**: musl には `/etc/ld.so.conf.d/` がないため、`opt-mysql4`・`local-php`（`mysql.so` / `pdo_mysql.so` / `mhash.so`）・`mysql-ruby` はすべてコンパイル時に RPATH を埋め込んでいます（`/etc/ld-musl-*.path` を変更せずに動作します）。
4. **自前再ビルド時の注意（`fortify-headers` / `mariadb-dev`）**: Alpine の GCC は既定で `_FORTIFY_SOURCE` が有効なため、MySQL 4.0 の `m_string.h` と衝突しないよう `Dockerfile` で `-U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0` を付与しています。また `apache2-dev` の依存で `mariadb-dev` が入るため、`mysql-ruby` 等を自前ビルドする際は必ず `--with-mysql-config=/opt/mysql40/bin/mysql_config` を明示してください。

### 導入後の確認コマンド

```bash
/usr/local/php/bin/php -v
/opt/mysql40/libexec/mysqld --no-defaults --version
/usr/bin/openssl verify -CAfile /path/to/ca.crt /path/to/server.crt               # 失敗（OS本体は無影響）
OPENSSL_CONF=/opt/openssl-allow-expired/openssl.cnf \
  /opt/openssl-allow-expired/bin/openssl verify -CAfile /path/to/ca.crt /path/to/server.crt  # : OK
grep -E 'lib(ssl|crypto)' /proc/$(cat /run/apache2/httpd.pid)/maps | awk '{print $6}' | sort -u
```

---

## Phase 2〜3: Alpine Linux での公式 PHP 8.4 移行

```text
[Alpine Linux 3.25+ (x86_64 / aarch64)]  ── Phase 3: PHP 8.4 移行完了状態 ──

  OS 標準 Apache 2.4 (mpm_event)
    ├── OS 標準 mod_ssl.so ──▶ /opt/openssl-allow-expired (必要時のみ継続)
    └── mod_proxy_fcgi ──▶ Alpine 公式 php84-fpm (community repo)
                             ├── php52_compat.php + PEAR::DB (PHP 8.4 対応版)
                             └── mysql40.so (php84-almalinux10/ext-mysql40 を
                                             Alpine の phpize84 でビルド)
                                    └──▶ opt-mysql4 (MySQL 4.0.30-Y2106-local)
```

1. **Alpine 公式 `php84-*` を導入**:
   ```bash
   apk add --no-cache php84 php84-fpm php84-dev php84-mbstring php84-gd php84-xml build-base
   ```
2. **`php84-almalinux10/` から `mysql40.so` をビルド＆互換キット配置**:
   - MySQL 4.0.30 の `libmysqlclient.a`（`-fPIC -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 --without-openssl`）と `php84-almalinux10/ext-mysql40/` を `phpize84` でビルドして `mysql40.so` を配置し、`php84-almalinux10/compat/`（`php52_compat.php` / `pear/` / `99-php52-compat.ini` / `scan_php52_compat.php`）を `/etc/php84/conf.d/` 側へ配置します。
3. **事前スキャン＆動作確認後に Phase 3 へ切替**:
   - 切替・切り戻し・SJIS 時の `internal_encoding = SJIS` の考え方は [`docs/almalinux10-migration-guide.md`](almalinux10-migration-guide.md) の Phase 2〜3 と同一です。

---

## 関連ドキュメント

- [`secpatched/alpine/README.md`](../secpatched/alpine/README.md)
- [`docs/almalinux10-migration-guide.md`](almalinux10-migration-guide.md)
- [`docs/almalinux10-mysql4-operations.md`](almalinux10-mysql4-operations.md)
