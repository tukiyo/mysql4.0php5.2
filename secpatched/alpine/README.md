# secpatched/alpine (Alpine Linux 3.25 `x86_64` / `aarch64` — `local-php` + `opt-openssl-allow-expired` `.apk`)

Alpine Linux 3.25（musl libc、既定ベース `alpine:3.25`、`x86_64` / `aarch64` 両対応）向けに、CentOS 5/6・AlmaLinux と同じ **`local-php` 形式** の PHP 5.2.17-SecPatched + MySQL 4.0.30-Y2106-local、および OS 標準の Apache 2.4 (`apache2-ssl` / `mod_ssl.so`) と組み合わせて使う隔離型 OpenSSL 3.5.x（`opt-openssl-allow-expired`）をビルドし、ネイティブ **`.apk` パッケージ**として出力する構成です。

## 主な特徴

- **1 つの `Dockerfile` で `x86_64` / `aarch64` 両対応**: `uname -m` に応じて OpenSSL ターゲットと `abuild` のアーキテクチャを自動切替します。
- **`local-php-5.2.17-r2.apk`（`local-php` 形式）**:
  - 12 本のセキュリティバックポートパッチ（`patches/php-5.2.17/security/01..12` + `99`）と OpenSSL 3.x API 互換パッチ（`php-5.2.17-openssl3.patch`）を適用
  - `/etc/*` 配下のファイルは一切含まず（設定サンプルは `/usr/share/doc/local-php/etc-samples/` に同梱）、PEAR CLI は `local-pear` へ分離、`/usr/local/php/bin/php` のみ strip、`ext/exif` 無効
  - musl libc 環境でも `/etc/ld-musl-*.path` を汚さないよう `mysql.so` / `pdo_mysql.so` / `mhash.so` / `mysqld` / `mysql` に RPATH を埋め込み済み
- **`opt-openssl-allow-expired`（`/opt/openssl-allow-expired/` 隔離配置）**:
  - Alpine 標準と同じバージョンの OpenSSL 3.5.x へ `patches/openssl/openssl-3.5-allow-expired-certificates.patch` を適用して `/opt/openssl-allow-expired/` に隔離配置
  - Alpine の `apache2-ssl`（`mod_ssl.so`）は純粋な OpenSSL 3.5.x リンクかつ既定で `mpm_prefork` が有効なため、Apache / `mod_ssl` のソースビルド不要でそのまま連携可能
  - `LD_LIBRARY_PATH=/opt/openssl-allow-expired/lib` と `OPENSSL_CONF=/opt/openssl-allow-expired/openssl.cnf` を `httpd` 起動時のみ渡すことで、システム側の `apk` / `sshd` / `curl` / `/usr/bin/openssl` には一切影響しません

## 格納ファイル

- `Dockerfile`（Alpine Linux `x86_64` / `aarch64` 向けビルド定義）
- `package-apks.sh`（全 10 `.apk` パッケージ + `xdebug52.so` を `/build/` へ出力）

## ビルドコマンド

```bash
# x86_64
docker build --platform linux/amd64 -f secpatched/alpine/Dockerfile -t tukiyo3/mysql4.0php5.2:alpine3.25-x86_64 .

# aarch64 (arm64)
docker build --platform linux/arm64 -f secpatched/alpine/Dockerfile -t tukiyo3/mysql4.0php5.2:alpine3.25-arm64 .
```

## インストール（クリーンな Alpine Linux 環境）

```bash
apk add --no-cache apache2 apache2-ssl libmcrypt libxml2 libpng libjpeg-turbo freetype ncurses-libs zlib libstdc++
apk add --allow-untrusted ./apk.alpine3.25.<arch>/*.apk
```

新規環境で PHP / Apache の設定サンプルを配置する場合：

```bash
cp -a /usr/share/doc/local-php/etc-samples/php.ini /etc/php.ini
cp -a /usr/share/doc/local-php/etc-samples/php.d /etc/
cp -a /usr/share/doc/local-php/etc-samples/apache2/conf.d/php.conf /etc/apache2/conf.d/
cp -a /usr/share/doc/local-php/etc-samples/apache2/conf.d/10-php52.conf /etc/apache2/conf.d/
```

## Apache 2.4 (`httpd`) で期限切れ証明書・SHA-1・TLS 1.0 を有効化する手順

- **コンテナ起動時（例）**:
  ```bash
  LD_LIBRARY_PATH=/opt/openssl-allow-expired/lib \
  OPENSSL_CONF=/opt/openssl-allow-expired/openssl.cnf \
    httpd -DFOREGROUND
  ```
- **OpenRC（VM / ベアメタル）**: `/etc/conf.d/apache2` に以下を追記して `rc-service apache2 restart`：
  ```sh
  export LD_LIBRARY_PATH="/opt/openssl-allow-expired/lib"
  export OPENSSL_CONF="/opt/openssl-allow-expired/openssl.cnf"
  ```

VirtualHost 側（`<VirtualHost *:443>`）には以下を指定します：

```apache
SSLEngine on
SSLProtocol all
SSLCipherSuite DEFAULT:@SECLEVEL=0
```
