# SecPatched Builds (`PHP 5.2.17-SecPatched` + `MySQL 4.0.30-Y2106-local`)

セキュリティバックポートパッチ 01〜12 を適用した **`PHP 5.2.17-SecPatched (5.2.17+sec202612)`** および 2106 年対応の **`opt-mysql4` (`4.0.30-Y2106-local`)** の各ディストリビューション向けビルド構成です。

全ディストリビューションで **`local-php` 形式**（RPM は `local-php-5.2.17-2.sec202612`、Alpine `.apk` は `local-php-5.2.17-r2.apk`。いずれも `/etc/*` 非含有、`local-pear` 分離、PHP 側期限切れパッチなし、`ext/exif` 無効、`bin/php` のみ strip）に統一しています。

- **AlmaLinux 8 / 9 / 10・Amazon Linux 2023 / 2027・Alpine Linux**: OS 本体の `openssl-libs` / `libssl3` を汚さずに Apache 2.4 (`mod_ssl`) で期限切れ・SHA-1・TLS 1.0 証明書を扱える隔離版 **`opt-openssl-allow-expired`**（`/opt/openssl-allow-expired/`）を同梱（AL2027 は公式同梱の `mod_ssl-ossl.so` を使用）。
- **CentOS 6 / CentOS 5**: 必要に応じて `files.centos6/`・`files.centos5/` のパッチ済み `openssl` RPM を併用。

## 対象ディストリビューション一覧

| ディレクトリ | 対象 OS | アーキテクチャ | PHP パッケージ | OpenSSL / 期限切れ対応 | 移行ガイド |
| :--- | :--- | :--- | :--- | :--- | :--- |
| [`almalinux10/`](almalinux10/) | AlmaLinux 10 (`x86_64_v2`) | `x86_64` | `local-php` | System OpenSSL 3.5.x + `opt-openssl-allow-expired` | [`docs/almalinux10-migration-guide.md`](../docs/almalinux10-migration-guide.md) |
| [`almalinux10-httpd22/`](almalinux10-httpd22/) | AlmaLinux 10 (`x86_64_v2`) + **Apache 2.2.34-SecPatched** | `x86_64` | `opt-httpd22` + `local-php-httpd22` | System OpenSSL 3.5.x + `opt-openssl-allow-expired`（2.2 構文・`SSLRequire` 維持） | [`almalinux10-httpd22/README.md`](almalinux10-httpd22/README.md) |
| [`almalinux9/`](almalinux9/) | AlmaLinux 9 (EOL 2032-05) | `x86_64` | `local-php` | System OpenSSL 3.5.x + `opt-openssl-allow-expired` | [`docs/almalinux9-migration-guide.md`](../docs/almalinux9-migration-guide.md) |
| [`almalinux8/`](almalinux8/) | AlmaLinux 8 (EOL 2029-05) | `x86_64` | `local-php` | System OpenSSL 1.1.1k + `opt-openssl-allow-expired` | [`docs/almalinux8-migration-guide.md`](../docs/almalinux8-migration-guide.md) |
| [`al2023/`](al2023/) | Amazon Linux 2023 (EOL 2029-06) | `x86_64` / `aarch64` | `local-php` | System OpenSSL 3.5.8 + `opt-openssl-allow-expired` | [`docs/al2023-migration-guide.md`](../docs/al2023-migration-guide.md) |
| [`al2027/`](al2027/) | Amazon Linux 2027 (Preview) | `aarch64` / `x86_64` | `local-php` | System OpenSSL 3.5.8 + `opt-openssl-allow-expired` (`mod_ssl-ossl.so`) | [`docs/al2027-migration-guide.md`](../docs/al2027-migration-guide.md) |
| [`alpine/`](alpine/) | Alpine Linux 3.25 (musl / `.apk`) | `x86_64` / `aarch64` | `local-php` (`.apk`) | System OpenSSL 3.5.x + `opt-openssl-allow-expired` | [`docs/alpine-migration-guide.md`](../docs/alpine-migration-guide.md) |
| [`alpine-httpd22/`](alpine-httpd22/) | Alpine Linux 3.25 + **Apache 2.2.34-SecPatched** | `x86_64` | `opt-httpd22` + `local-php-httpd22` (`.apk`) | System OpenSSL 3.5.x + `opt-openssl-allow-expired`（2.2 構文・`SSLRequire` 維持） | [`alpine-httpd22/README.md`](alpine-httpd22/README.md) |
| [`centos6/`](centos6/) | CentOS 6.10 (`Vault` + `EPEL 6`) | `x86_64` | `local-php` | System OpenSSL 1.0.1e（`files.centos6/` で併用可） | [`docs/centos5-centos6-migration-guide.md`](../docs/centos5-centos6-migration-guide.md) |
| [`centos6-httpd22/`](centos6-httpd22/) | CentOS 6.10 + **Apache 2.2.34-SecPatched** | `x86_64` | `opt-httpd22` + `local-php-httpd22` | System OpenSSL 1.0.1e（OS `httpd 2.2.15` と非衝突、`files.centos6/` 併用可） | [`centos6-httpd22/README.md`](centos6-httpd22/README.md) |
| [`centos5.i386/`](centos5.i386/) | CentOS 5.11 (`Vault` + `EPEL 5`) | `i386` | `local-php` | System OpenSSL 0.9.8e（`files.centos5/` で併用可） | [`docs/centos5-centos6-migration-guide.md`](../docs/centos5-centos6-migration-guide.md) |
| [`centos5.i386-httpd22/`](centos5.i386-httpd22/) | CentOS 5.11 + **Apache 2.2.34-SecPatched** | `i386` (QEMU) | `opt-httpd22` + `local-php-httpd22` | System OpenSSL 0.9.8e（隔離 APR 1.5 + 静的 PCRE 8.45、`files.centos5/` 併用可） | [`centos5.i386-httpd22/README.md`](centos5.i386-httpd22/README.md) |

## ビルド例（リポジトリルートから実行）

```bash
# AlmaLinux 10 / 9 / 8 (x86_64)
docker build --platform linux/amd64 -f secpatched/almalinux10/Dockerfile -t tukiyo3/mysql4.0php5.2:almalinux10-openssl3-x86_64 .
docker build -f secpatched/almalinux10-httpd22/Dockerfile -t tukiyo3/mysql4.0php5.2:almalinux10-httpd22-x86_64 .
docker build --platform linux/amd64 -f secpatched/almalinux9/Dockerfile  -t tukiyo3/mysql4.0php5.2:almalinux9-openssl3-x86_64 .
docker build --platform linux/amd64 -f secpatched/almalinux8/Dockerfile  -t tukiyo3/mysql4.0php5.2:almalinux8-secpatched-x86_64 .

# Amazon Linux 2023 / 2027
docker build --platform linux/amd64 -f secpatched/al2023/Dockerfile -t tukiyo3/mysql4.0php5.2:al2023-x86_64 .
docker build --platform linux/arm64 -f secpatched/al2027/Dockerfile -t tukiyo3/mysql4.0php5.2:al2027-arm64 .
docker build --platform linux/amd64 -f secpatched/al2027/Dockerfile -t tukiyo3/mysql4.0php5.2:al2027-x86_64 .

# Alpine Linux 3.25 (x86_64 / aarch64)
docker build --platform linux/amd64 -f secpatched/alpine/Dockerfile -t tukiyo3/mysql4.0php5.2:alpine3.25-x86_64 .
docker build --platform linux/amd64 -f secpatched/alpine-httpd22/Dockerfile -t tukiyo3/mysql4.0php5.2:alpine3.25-httpd22-x86_64 .
docker build --platform linux/arm64 -f secpatched/alpine/Dockerfile -t tukiyo3/mysql4.0php5.2:alpine3.25-arm64 .

# CentOS 6 (x86_64)
docker build --platform linux/amd64 -f secpatched/centos6/Dockerfile -t tukiyo3/mysql4.0php5.2:centos6-secpatched .
docker build --platform linux/amd64 -f secpatched/centos6-httpd22/Dockerfile -t tukiyo3/mysql4.0php5.2:centos6-httpd22-x86_64 .

# CentOS 5.11 (i386, 要ベースイメージ bootstrap-base.sh)
./secpatched/centos5.i386/bootstrap-base.sh
docker build -f secpatched/centos5.i386/Dockerfile -t tukiyo3/mysql4.0php5.2:centos5-i386-secpatched .
docker build -f secpatched/centos5.i386-httpd22/Dockerfile -t tukiyo3/mysql4.0php5.2:centos5-i386-httpd22 .
```

共通パッチはトップレベルの [`../patches/`](../patches/) を参照しています。
