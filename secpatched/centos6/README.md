# CentOS 6 (`x86_64`) — SecPatched 版

既存の従来版（`Dockerfile/centos6*`, `files.centos6/`）を一切変更せず、**PHP 5.2.17-SecPatched (`5.2.17+sec202612`)** および **MySQL 4.0.30-Y2106-local** を組み込んだ CentOS 6 向け SecPatched ビルドです。

## 主な特徴（従来版 CentOS 6 との違い）

- **PHP 5.2.17-SecPatched** (`alt-php52-5.2.17-SecPatched.local.el6.x86_64.rpm`)
  - 12 本のセキュリティバックポートパッチ (`patches/php-5.2.17/security/01..12`) + バージョン識別 (`99`) を適用
  - `Provides: local-php = 5.2.17` / `Obsoletes: local-php < 5.2.17-999` により、既存の `local-php` からのスムーズな置き換えが可能
  - `--enable-exif` を組み込み（CVE-2019-9638 対策済み）
  - **設定可能な期限切れ証明書許可**: `/etc/php52-openssl.cnf` の独立セクション `[php52_compat]`（既定 `allow_expired_certs = no`）で ON/OFF 切替可能。`phpinfo()` には出力されず、Apache 2.2 起動時に `error_log` へ状態を出力します
  - OS 標準の OpenSSL 1.0.1e / Apache 2.2.15 / Ruby 1.8.7 / `libmcrypt` / `mhash` をそのまま利用
- **MySQL 4.0.30-Y2106-local** (`opt-mysql4-4.0.30-Y2106.local.el6.x86_64.rpm`)
  - 従来版 CentOS 6 と同じ `/opt/mysql` 配置を維持しつつ、unsigned 32-bit `TIMESTAMP`（2106-02-07 06:28:15 UTC まで対応）パッチを適用

## ビルド手順

リポジトリルートから実行してください（**x86_64 Linux ホストまたは QEMU ベースの VM 上でのビルドを推奨**）：

> **Apple Silicon (M1/M2/M3/M4) 環境での注意**
> CentOS 6 の `glibc 2.12` は Apple Rosetta 2 上で `/bin/true` などの基本コマンドも含め約 0.2〜1% の確率で `execve` 時に散発 SIGSEGV する既知の非互換があります。Apple Silicon Mac でビルドする場合は Rosetta 2 ではなく QEMU モード（例: `colima start --arch x86_64 --vm-type=qemu`）または実機の `x86_64` Linux / EC2 / GitHub Actions (`ubuntu-latest`) 上でビルドしてください。

```bash
docker build --platform linux/amd64 \
  -f secpatched/centos6/Dockerfile \
  -t tukiyo3/mysql4.0php5.2:centos6-secpatched .
```

## RPM の取り出し

```bash
mkdir -p rpm.centos6-secpatched.x86_64
docker run --rm --platform linux/amd64 \
  -v "$PWD/rpm.centos6-secpatched.x86_64:/out" \
  tukiyo3/mysql4.0php5.2:centos6-secpatched \
  bash -c 'cp -a /build/. /out/'
```

## インストール（CentOS 6 サーバ上）

```bash
yum localinstall -y rpm.centos6-secpatched.x86_64/*.rpm
```

期限切れ証明書を許可する場合は `/etc/php52-openssl.cnf` の `[php52_compat]` 配下を `allow_expired_certs = yes` に変更し、`service httpd restart` を実行して `/var/log/httpd/error_log` に以下が出ることを確認します：

```text
[alt-php52/openssl] allow_expired_certs=ENABLED (source: /etc/php52-openssl.cnf)
```
