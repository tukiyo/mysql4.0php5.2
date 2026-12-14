# secpatched/al2023 (Amazon Linux 2023 — `local-php` + `opt-openssl-allow-expired`)

Amazon Linux 2023（`public.ecr.aws/amazonlinux/amazonlinux:2023`, サポート期限 2029-06-30, GCC 11.5 / glibc 2.34 / OpenSSL 3.5.8）向けに、CentOS 5/6・AlmaLinux 10 と同じ **`local-php` 形式** の PHP 5.2.17-SecPatched + MySQL 4.0.30-Y2106-local、および隔離版 OpenSSL 3.5.8（`opt-openssl-allow-expired`）をビルド・RPM 化する構成です。

## 主な特徴

- **`local-php-5.2.17-2.sec202612.amzn2023`（`local-php` 形式）**:
  - 12 本のセキュリティバックポートパッチ（`01..12` + `99`）と OpenSSL 3.x API 互換パッチを適用（PHP 側期限切れパッチなし、`ext/exif` 無効）
  - `/etc/*` ファイル非含有（設定サンプルは `/usr/share/doc/local-php/etc-samples/` に同梱）、PEAR CLI は `local-pear` へ分離、`/usr/local/php/bin/php` のみ strip
- **`opt-openssl-allow-expired-3.5.8-1.amzn2023`（`/opt/openssl-allow-expired/` 隔離配置）**:
  - Amazon Linux 2023 公式 `openssl` SRPM ベースで期限切れ証明書許可パッチを適用（`AutoReqProv: no`・`/etc/ld.so.conf.d/` 非登録、OS の `openssl-libs` を一切改変しません）
  - Apache 2.4 (`httpd` + OS 標準 `mod_ssl`) へ systemd drop-in で `LD_LIBRARY_PATH` と `OPENSSL_CONF` を渡すだけで、期限切れ SHA-1 / TLS 1.0 / `SSLVerifyClient require` に対応します（Apache 2.4 / `mod_ssl` のソースビルド不要）

## ビルドコマンド

```bash
docker build --platform linux/amd64 -f secpatched/al2023/Dockerfile -t tukiyo3/mysql4.0php5.2:al2023-x86_64 .
```

## インストール（クリーンな Amazon Linux 2023 環境）

```bash
dnf install -y --setopt=install_weak_deps=False ./rpm.al2023.x86_64/*.rpm httpd mod_ssl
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
mkdir -p /etc/systemd/system/httpd.service.d
cp /usr/share/doc/opt-openssl-allow-expired/httpd-openssl-allow-expired.conf.example \
   /etc/systemd/system/httpd.service.d/10-openssl-allow-expired.conf
systemctl daemon-reload
systemctl restart httpd
```

VirtualHost 側には `SSLProtocol all` と `SSLCipherSuite DEFAULT:@SECLEVEL=0` を指定します。
