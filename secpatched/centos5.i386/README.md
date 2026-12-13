# CentOS 5.11 (`i386`) — SecPatched 版

CentOS 5.11 32bit（`i386` / `i686`）向けに、従来の `local-php-5.2.17-1` 構成と互換性を維持したまま **PHP 5.2.17-SecPatched (`5.2.17+sec202612`)** をビルド・RPM 化する構成です。

## 主な特徴（従来版 CentOS 5 `i386` との違い）

- **PHP 5.2.17-SecPatched** (`local-php-5.2.17-2.sec202612.i386.rpm`)
  - 12 本のセキュリティバックポートパッチ（`patches/php-5.2.17/security/01..12`）+ バージョン識別（`99`）を適用
  - 既存 `local-php-5.2.17-1.i386` から素の `rpm -Uvh local-php-5.2.17-2.sec202612.i386.rpm` で単体アップグレード可能（`/etc/*` ファイルは一切含まず既存設定を上書きしません。また PEAR CLI は `local-pear` へ分離済み）
  - `/usr/local/php/bin/php` のみ strip（`libphp5.so`・拡張 `.so` は非 strip）で従来ビルド手法に揃えています
  - OS 標準の OpenSSL 0.9.8e / Apache 2.2.3 をそのまま利用（PHP 側への期限切れ証明書パッチは入れていません）
- **補助パッケージ**: `local-pear-1.0-1.noarch.rpm`（`Requires: local-php = 5.2.17`）・`local-re2c-0.16-1.i386.rpm`・`xdebug52.so`

## ビルド手順

x86_64 Linux ホストまたは QEMU x86_64 VM（Apple Silicon Mac の場合は `colima start c6qemu --arch x86_64 --vm-type=qemu` 等）上で、リポジトリルートから実行します：

```bash
# 1. CentOS 5.11 i386 ベースイメージ（centos511-i386:base）を作成
./secpatched/centos5.i386/bootstrap-base.sh

# 2. SecPatched RPM をビルド
docker build -f secpatched/centos5.i386/Dockerfile -t tukiyo3/mysql4.0php5.2:centos5-i386-secpatched .
```

## RPM の取り出し

```bash
mkdir -p rpm.centos5-secpatched.i386
CID=$(docker create tukiyo3/mysql4.0php5.2:centos5-i386-secpatched)
docker cp "$CID:/build/." rpm.centos5-secpatched.i386/
docker rm "$CID"
```

## インストール（CentOS 5.11 `i386` サーバ上）

既存サーバの `local-php-5.2.17-1` のみ差し替える場合：

```bash
rpm -Uvh rpm.centos5-secpatched.i386/local-php-5.2.17-2.sec202612.i386.rpm
service httpd restart
```

※ `local-php` に同梱の `mcrypt.so` は CentOS 5 の `libtool-ltdl`（`libltdl.so.3`）に依存します（通常は既存環境へ導入済み）。

## 期限切れ証明書許可（`files.centos5/allow_expired_certificates/openssl-0.9.8e-40` 併用時）

CentOS 5.11（`i686`）環境で期限切れ証明書許可が必要な場合は、[`files.centos5/allow_expired_certificates/openssl-0.9.8e-40/`](../../files.centos5/allow_expired_certificates/openssl-0.9.8e-40/) のパッチ済み `openssl-0.9.8e-40.el5_11.i686.rpm` を併用してください（本 `local-php` は OS の `libssl.so.6` / `libcrypto.so.6` をそのまま共有します）。

```bash
rpm -Uvh --force files.centos5/allow_expired_certificates/openssl-0.9.8e-40/dist/openssl-0.9.8e-40.el5_11.i686.rpm
service httpd restart
```
