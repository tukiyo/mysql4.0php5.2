# CentOS 6 (`x86_64`) — SecPatched 版

既存の従来版（`Dockerfile/centos6*`, `files.centos6/`）を一切変更せず、**PHP 5.2.17-SecPatched (`5.2.17+sec202612`)** および **MySQL 4.0.30-Y2106-local** を組み込んだ CentOS 6 向け SecPatched ビルドです。

## 主な特徴（従来版 CentOS 6 との違い）

- **PHP 5.2.17-SecPatched** (`local-php-5.2.17-2.sec202612.el6.x86_64.rpm`)
  - 12 本のセキュリティバックポートパッチ (`patches/php-5.2.17/security/01..12`) + バージョン識別 (`99`) を適用
  - 既存 `local-php-5.2.17-1` から素の `rpm -Uvh local-php-5.2.17-2.sec202612.el6.x86_64.rpm` で単体アップグレード可能（`/etc/*` ファイルは一切含まず既存設定を上書きしません。また PEAR CLI は `local-pear` へ分離済み）
  - 従来ビルドと同じく `ext/exif` は無効（ソースへは CVE-2019-9638 パッチ適用済み）
  - OS 標準の OpenSSL 1.0.1e / Apache 2.2.15 / Ruby 1.8.7 / `libmcrypt` / `mhash` をそのまま利用（`archive` 版と同じく PHP 側への期限切れ証明書パッチは入れていません）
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

既存サーバの `local-php-5.2.17-1` のみ差し替える場合は以下を実行します：

```bash
rpm -Uvh rpm.centos6-secpatched.x86_64/local-php-5.2.17-2.sec202612.el6.x86_64.rpm
service httpd restart
```

## 期限切れ証明書許可（`files.centos6/allow_expired_certificates/openssl-1.0.1e-58` 併用時）の確認方法

CentOS 6 環境で期限切れ証明書許可が必要な場合は、`files.centos6/allow_expired_certificates/openssl-1.0.1e-58/` のパッチ済み `openssl-1.0.1e-58.el6.x86_64.rpm` を併用します（本 `local-php` は OS の `libssl.so.10` / `libcrypto.so.10` をそのまま共有するため共存可能です）。

```bash
# 自前パッチ済み openssl RPM かどうか確認（Vendor: (none) / Signature: (none)）
rpm -qi openssl | grep -E "^(Name|Version|Release|Build Date|Build Host|Signature)"

# 期限切れ証明書の検証（パッチ適用済みなら error 10 が出ず 1行で ": OK" が返る）
sudo openssl verify -CAfile /path/to/ca.crt /path/to/server.crt
```

通常の OpenSSL（未パッチ）では以下のように `error 10` が出力されます（古い OpenSSL の `openssl verify` はエラー行の最後に `OK` を表示することがあるため、`error 10` の有無で判定してください）：

```text
/path/to/server.crt: /C=JP/ST=Tokyo/O=Example Inc/OU=CA Section/CN=Example CA/emailAddress=ca-admin@example.com
error 10 at 1 depth lookup:certificate has expired
/C=JP/ST=Tokyo/O=Example Inc/CN=example.com/emailAddress=webmaster@example.com
error 10 at 0 depth lookup:certificate has expired
OK
```

パッチ済み RPM では `error 10` が出ず、以下のみ返ります：

```text
/path/to/server.crt: OK
```
