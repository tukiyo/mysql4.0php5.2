# CentOS 5.11 (`i386` / QEMU) + Apache HTTP Server 2.2.34-SecPatched (`opt-httpd22`)

CentOS 5.11（`i386` / 32-bit）上で、OS 標準の `httpd 2.2.3`・`apr 1.2.7`・`pcre 6.6` を上書きせず隔離ディレクトリ `/opt/httpd22/` へ **Apache HTTP Server 2.2.34-SecPatched**（EOL 後セキュリティバックポート 01〜12 適用済み）と対応する **`local-php-httpd22`**（32-bit non-ZTS）を導入するためのビルド構成です。

- **バンドル APR 1.5.2 / APR-util 1.5.4 + 静的 PCRE 8.45**: `--with-included-apr` と `-Wl,-rpath,/opt/httpd22/lib` により `/opt/httpd22/lib/` へ完全隔離しており、CentOS 5 標準の `apr 1.2.7` や `httpd 2.2.3` と衝突しません。
- **OS 標準 OpenSSL `0.9.8e` リンク**: 期限切れ・SHA-1・TLS 1.0 証明書が必要な場合は [`../../files.centos5/allow_expired_certificates/openssl-0.9.8e-40/`](../../files.centos5/allow_expired_certificates/openssl-0.9.8e-40/) のパッチ済み `openssl` RPM をそのまま併用できます。

## パッケージ構成（`rpm.centos5-httpd22.i386/`）

| パッケージ / ファイル | 内容 |
| :--- | :--- |
| `opt-httpd22-2.2.34-1.sec202612.i386.rpm` | `/opt/httpd22/` 一式（32-bit `i386`、`prefork` MPM、隔離 APR 1.5 + 静的 PCRE 8.45、OS 標準 OpenSSL 0.9.8e リンク、CVE 01〜12 適用済み）+ SysV init スクリプト `/etc/init.d/opt-httpd22`。OS 標準 `httpd 2.2.3` と非衝突。 |
| `local-php-httpd22-5.2.17-2.sec202612.i386.rpm` | `/usr/local/php/*` + `/opt/httpd22/modules/libphp5.so`（32-bit non-ZTS、`Provides: local-php = 5.2.17-2.sec202612`、`Conflicts: local-php`、`/etc/*` 非含有）。既存の `rpm.centos5-secpatched.i386/` 内 `local-pear` 等とそのまま共存。 |
| `xdebug52-httpd22.so` | 32-bit 開発・デバッグ用 Xdebug 拡張（任意配置）。 |

## ビルド手順（QEMU `x86_64` VM / Linux `x86_64` ホスト上、リポジトリルートから実行）

※ Apple Silicon Mac の場合は QEMU ベースの `colima-c6qemu` コンテキスト上で実行します（Rosetta 2 は 32-bit `i386` バイナリを実行できないため）。

```bash
# 0. 未作成の場合のみベースイメージ centos511-i386:base を作成
./secpatched/centos5.i386/bootstrap-base.sh

# 1. Docker イメージビルド（CentOS 5.11 i386）
docker --context colima-c6qemu build -f secpatched/centos5.i386-httpd22/Dockerfile \
  -t tukiyo3/mysql4.0php5.2:centos5-i386-httpd22 .

# 2. RPM をホストへ取り出す
mkdir -p rpm.centos5-httpd22.i386
docker --context colima-c6qemu run --rm -v "$(pwd)/rpm.centos5-httpd22.i386:/out" \
  tukiyo3/mysql4.0php5.2:centos5-i386-httpd22 \
  bash -c 'cp -a /build/* /out/'
```

## インストール・切替手順（CentOS 5.11 `i386` 実機）

```bash
# 1. opt-httpd22 を導入（OS 標準 httpd 2.2.3 はそのまま残る）
rpm -Uvh rpm.centos5-httpd22.i386/opt-httpd22-*.rpm

# 2. local-php を opt-httpd22 対応版へ入れ替え（既存 /etc/php.ini・/etc/php.d/* は触らない）
rpm -e --nodeps local-php 2>/dev/null || true
rpm -Uvh rpm.centos5-httpd22.i386/local-php-httpd22-*.rpm

# 3. 構文確認 & サービス切替
/opt/httpd22/bin/httpd -v
/opt/httpd22/bin/httpd -t
service httpd stop
chkconfig httpd off
chkconfig --add opt-httpd22
chkconfig opt-httpd22 on
service opt-httpd22 start
```
