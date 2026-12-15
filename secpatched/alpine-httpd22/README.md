# Alpine Linux 3.25 (`x86_64`) + Apache HTTP Server 2.2.34-SecPatched (`opt-httpd22`)

Alpine Linux 3.25（`x86_64` / musl libc / OpenSSL 3.5.x）上で、Apache HTTP Server **2.2.34-SecPatched**（EOL 後セキュリティバックポート 01〜12 適用済み）および **`PHP 5.2.17-SecPatched`（non-ZTS）** を動かすための隔離 `.apk` ビルド構成です。

既存の [`../alpine/`](../alpine/)（`apk.alpine3.25.x86_64/`）の `opt-mysql4`・`opt-mhash`・`local-pear`・`opt-openssl-allow-expired` とそのまま組み合わせて利用できます。

## パッケージ構成（`apk.alpine3.25-httpd22.x86_64/`）

| パッケージ / ファイル | 内容 |
| :--- | :--- |
| `opt-httpd22-2.2.34-r1.apk` | `/opt/httpd22/` 一式（`prefork` MPM・静的リンク PCRE 8.45・OpenSSL 3.5.x 対応 `mod_ssl`・CVE 01〜12 適用済み）+ OpenRC スクリプト `/etc/init.d/opt-httpd22` + `opt-openssl-allow-expired` 用環境変数サンプル。OS 標準 `apache2` 2.4 と非衝突。 |
| `local-php-httpd22-5.2.17-r2.apk` | `/usr/local/php/*` + `/opt/httpd22/modules/libphp5.so`（non-ZTS `no-debug-non-zts-20060613`、`provides="local-php=5.2.17-r2"`、`!local-php`、`/etc/*` 非含有、サンプルは `/usr/share/doc/local-php/etc-samples/`）。 |
| `xdebug52-httpd22.so` | 開発・デバッグ用 Xdebug 拡張（任意配置）。 |

### 併用する Alpine 3.25 共通 `.apk`（`apk.alpine3.25.x86_64/`）

- `opt-mysql4-4.0.30-r0.apk`
- `opt-mhash-0.9.9.9-r0.apk`
- `local-pear-1.0-r0.apk`
- `opt-openssl-allow-expired-3.5.10-r0.apk`（期限切れ・SHA-1・TLS 1.0 証明書を `opt-httpd22` のみで許可する場合）

## 適用済みセキュリティパッチ

詳細は [`../../patches/httpd-2.2.34/README.md`](../../patches/httpd-2.2.34/README.md) および [`../../patches/php-5.2.17/README.md`](../../patches/php-5.2.17/README.md) を参照してください。

## ビルド手順（リポジトリルートから実行）

```bash
# 1. Docker イメージビルド（Alpine 3.25 x86_64）
docker build --platform linux/amd64 -f secpatched/alpine-httpd22/Dockerfile \
  -t tukiyo3/mysql4.0php5.2:alpine3.25-httpd22-x86_64 .

# 2. APK をホストへ取り出す
mkdir -p apk.alpine3.25-httpd22.x86_64
docker run --rm --platform linux/amd64 -v "$(pwd)/apk.alpine3.25-httpd22.x86_64:/out" \
  tukiyo3/mysql4.0php5.2:alpine3.25-httpd22-x86_64 \
  bash -c 'cp -a /build/* /out/'
```

## インストール・起動手順（Alpine 3.25 実機 / コンテナ）

```bash
# 1. 依存パッケージとローカル APK を導入
apk add --no-cache --allow-untrusted \
  apr apr-util expat zlib openssl libxml2 libpng libjpeg-turbo freetype libmcrypt ncurses-libs libstdc++ libgcc \
  apk.alpine3.25.x86_64/opt-mhash-*.apk \
  apk.alpine3.25.x86_64/opt-mysql4-*.apk \
  apk.alpine3.25.x86_64/opt-openssl-allow-expired-*.apk \
  apk.alpine3.25-httpd22.x86_64/opt-httpd22-*.apk \
  apk.alpine3.25-httpd22.x86_64/local-php-httpd22-*.apk \
  apk.alpine3.25.x86_64/local-pear-*.apk

# 2. 初回のみ PHP 設定テンプレートをコピー
cp -an /usr/share/doc/local-php/etc-samples/php.ini /etc/php.ini
cp -an /usr/share/doc/local-php/etc-samples/php.d /etc/

# 3. 期限切れ・SHA-1・TLS 1.0 証明書を opt-httpd22 のみで許可する場合
cp -a /usr/share/doc/opt-httpd22/opt-httpd22-openssl-allow-expired.env.example /etc/conf.d/opt-httpd22

# 4. 構文確認 & 起動（コンテナ実行時は環境変数を付けて起動）
/opt/httpd22/bin/httpd -v
LD_LIBRARY_PATH=/opt/openssl-allow-expired/lib \
OPENSSL_CONF=/opt/openssl-allow-expired/openssl.cnf \
  /opt/httpd22/bin/httpd -k start
```
