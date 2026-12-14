# secpatched/al2027 (Amazon Linux 2027 Public Preview — `local-php` + `opt-openssl-allow-expired`)

Amazon Linux 2027（`public.ecr.aws/amazonlinux/amazonlinux:2027`, GCC 16 / glibc 2.44 / OpenSSL 3.5.8 / `dnf5`）向けに、CentOS 5/6・AlmaLinux 10 と同じ **`local-php` 形式** の PHP 5.2.17-SecPatched + MySQL 4.0.30-Y2106-local、および隔離版 OpenSSL 3.5.8（`opt-openssl-allow-expired`）をビルド・RPM 化する構成です。

## 主な特徴

- **`local-php-5.2.17-2.sec202612.amzn2027`（`local-php` 形式）**:
  - 12 本のセキュリティバックポートパッチ（`01..12` + `99`）と OpenSSL 3.x API 互換パッチを適用（PHP 側期限切れパッチなし、`ext/exif` 無効）
  - `/etc/*` ファイル非含有（設定サンプルは `/usr/share/doc/local-php/etc-samples/` に同梱）、PEAR CLI は `local-pear` へ分離、`/usr/local/php/bin/php` のみ strip
- **`opt-openssl-allow-expired-3.5.8-1.amzn2027`（`/opt/openssl-allow-expired/` 隔離配置）**:
  - Amazon Linux 2027 公式 `openssl` SRPM ベースで期限切れ証明書許可パッチを適用（`AutoReqProv: no`・`/etc/ld.so.conf.d/` 非登録、OS の `openssl-libs`・`aws-lc-libs` を一切改変しません）
  - **Amazon Linux 2027 公式 `mod_ssl` パッケージには OpenSSL リンク版の `/usr/lib64/httpd/modules/mod_ssl-ossl.so` が標準同梱されている**ため、Apache 2.4 や `mod_ssl.so` のソースビルドは不要です。`/etc/httpd/conf.modules.d/00-ssl.conf` の `LoadModule` を `mod_ssl-ossl.so` へ切り替えて systemd drop-in を配置するだけで、期限切れ SHA-1 / TLS 1.0 / `SSLVerifyClient require` に対応します（`00-ssl.conf` は `%config(noreplace)` のため `dnf5 upgrade` で上書きされません）。

## ビルドコマンド

```bash
# aarch64 (Graviton / arm64)
docker build --platform linux/arm64 -f secpatched/al2027/Dockerfile -t tukiyo3/mysql4.0php5.2:al2027-arm64 .

# x86_64（※ AL2027 は -march=x86-64-v3 前提のため、Apple Silicon Mac では Rosetta 2 ではなく QEMU x86_64 VM 上でのビルドを推奨）
docker build --platform linux/amd64 -f secpatched/al2027/Dockerfile -t tukiyo3/mysql4.0php5.2:al2027-x86_64 .
```

## インストール（クリーンな Amazon Linux 2027 環境）

```bash
# aarch64 の場合（x86_64 の場合は rpm.al2027.x86_64 を指定）
dnf5 install -y --setopt=install_weak_deps=False ./rpm.al2027.<arch>/*.rpm httpd mod_ssl
```

新規サーバで PHP / Apache の設定サンプルを配置する場合：

```bash
cp -a /usr/share/doc/local-php/etc-samples/php.ini /etc/php.ini
cp -a /usr/share/doc/local-php/etc-samples/php.d /etc/
cp -a /usr/share/doc/local-php/etc-samples/httpd/conf.d/php.conf /etc/httpd/conf.d/
cp -a /usr/share/doc/local-php/etc-samples/httpd/conf.modules.d/10-php52.conf /etc/httpd/conf.modules.d/
```

※ `mod_php5`（`libphp5.so`）を動かす場合は `/etc/httpd/conf.modules.d/00-mpm.conf` で `mpm_prefork_module` を有効にしてください。

## Apache 2.4 (`httpd`) で期限切れ証明書・SHA-1・TLS 1.0 を有効化する手順

```bash
# 1. /etc/httpd/conf.modules.d/00-ssl.conf で公式 mod_ssl を AWS-LC 版から OpenSSL 版へ切替
sed -i 's|^LoadModule ssl_module modules/mod_ssl-awslc.so|#LoadModule ssl_module modules/mod_ssl-awslc.so|; s|^#LoadModule ssl_module modules/mod_ssl-ossl.so|LoadModule ssl_module modules/mod_ssl-ossl.so|' /etc/httpd/conf.modules.d/00-ssl.conf

# 2. httpd のみ /opt/openssl-allow-expired を使う systemd drop-in を配置
mkdir -p /etc/systemd/system/httpd.service.d
cp /usr/share/doc/opt-openssl-allow-expired/httpd-openssl-allow-expired.conf.example \
   /etc/systemd/system/httpd.service.d/10-openssl-allow-expired.conf
systemctl daemon-reload
systemctl restart httpd
```

VirtualHost 側には `SSLProtocol all` と `SSLCipherSuite DEFAULT:@SECLEVEL=0` を指定します。
