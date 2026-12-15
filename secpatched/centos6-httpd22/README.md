# CentOS 6 (`x86_64`) + Apache HTTP Server 2.2.34-SecPatched (`opt-httpd22`)

CentOS 6.10（`x86_64`）上で、OS 標準の `httpd 2.2.15` を上書きせず隔離ディレクトリ `/opt/httpd22/` へ **Apache HTTP Server 2.2.34-SecPatched**（EOL 後セキュリティバックポート 01〜12 適用済み）と対応する **`local-php-httpd22`**（non-ZTS）を導入するためのビルド構成です。

OS 標準 OpenSSL `1.0.1e` をそのままリンクするため、期限切れ・SHA-1・TLS 1.0 証明書が必要な場合は [`../../files.centos6/allow_expired_certificates/openssl-1.0.1e-58/`](../../files.centos6/allow_expired_certificates/openssl-1.0.1e-58/) のパッチ済み `openssl` RPM をそのまま併用できます。

## パッケージ構成（`rpm.centos6-httpd22.x86_64/`）

| パッケージ / ファイル | 内容 |
| :--- | :--- |
| `opt-httpd22-2.2.34-1.sec202612.el6.x86_64.rpm` | `/opt/httpd22/` 一式（`prefork` MPM・静的リンク PCRE 8.45・OS 標準 OpenSSL 1.0.1e リンク・CVE 01〜12 適用済み）+ SysV init スクリプト `/etc/init.d/opt-httpd22`。OS 標準 `httpd 2.2.15` と非衝突。 |
| `local-php-httpd22-5.2.17-2.sec202612.el6.x86_64.rpm` | `/usr/local/php/*` + `/opt/httpd22/modules/libphp5.so`（non-ZTS、`Provides: local-php = 5.2.17-2.sec202612.el6`、`Conflicts: local-php`、`/etc/*` 非含有）。既存の `rpm.centos6-secpatched.x86_64/` 内 `opt-mysql4`・`local-pear` 等とそのまま共存。 |
| `xdebug52-httpd22.so` | 開発・デバッグ用 Xdebug 拡張（任意配置）。 |

## 適用済みセキュリティパッチ

詳細は [`../../patches/httpd-2.2.34/README.md`](../../patches/httpd-2.2.34/README.md) および [`../../patches/php-5.2.17/README.md`](../../patches/php-5.2.17/README.md) を参照してください。

## ビルド手順（リポジトリルートから実行）

```bash
# 1. Docker イメージビルド（CentOS 6 x86_64）
docker build --platform linux/amd64 -f secpatched/centos6-httpd22/Dockerfile \
  -t tukiyo3/mysql4.0php5.2:centos6-httpd22-x86_64 .

# 2. RPM をホストへ取り出す
mkdir -p rpm.centos6-httpd22.x86_64
docker run --rm --platform linux/amd64 -v "$(pwd)/rpm.centos6-httpd22.x86_64:/out" \
  tukiyo3/mysql4.0php5.2:centos6-httpd22-x86_64 \
  bash -c 'cp -a /build/* /out/'
```

## インストール・切替手順（CentOS 6 実機）

```bash
# 1. opt-httpd22 を導入（OS 標準 httpd 2.2.15 はそのまま残る）
rpm -Uvh rpm.centos6-httpd22.x86_64/opt-httpd22-*.rpm

# 2. local-php を opt-httpd22 対応版へ入れ替え（既存 /etc/php.ini・/etc/php.d/* は触らない）
rpm -e --nodeps local-php 2>/dev/null || true
rpm -Uvh rpm.centos6-httpd22.x86_64/local-php-httpd22-*.rpm

# 3. 構文確認 & サービス切替
/opt/httpd22/bin/httpd -v
/opt/httpd22/bin/httpd -t
service httpd stop
chkconfig httpd off
chkconfig --add opt-httpd22
chkconfig opt-httpd22 on
service opt-httpd22 start
```
