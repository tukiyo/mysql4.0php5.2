# secpatched/almalinux10 (AlmaLinux 10 `x86_64` — `local-php` + `opt-openssl-allow-expired`)

AlmaLinux 10（`x86_64_v2` / `x86_64`）向けに、CentOS 5/6 と同じ **`local-php` 形式** の PHP 5.2.17-SecPatched + MySQL 4.0.30-Y2106-local、および OS 標準の Apache 2.4 (`mod_ssl`) と組み合わせて使う隔離型 OpenSSL 3.x（`opt-openssl-allow-expired`）をビルド・RPM 化するための構成です。

## 主な特徴

- **`local-php-5.2.17-2.sec202612.el10`（CentOS 5/6 互換の `local-php` 形式）**:
  - 12 本のセキュリティバックポートパッチ（`patches/php-5.2.17/security/01..12` + `99`）と OpenSSL 3.x API 互換パッチ（`php-5.2.17-openssl3.patch`）を適用
  - PHP 側の独自期限切れ証明書パッチは入れず、OpenSSL 層（`opt-openssl-allow-expired`）へ責務を統一
  - `/etc/*` 配下のファイルは一切含まず（既存設定を上書きしません。新規構築用サンプルは `/usr/share/doc/local-php/etc-samples/` に同梱）、PEAR CLI は `local-pear` へ分離、`/usr/local/php/bin/php` のみ strip
- **`opt-openssl-allow-expired-3.5.10-1.el10`（`/opt/openssl-allow-expired/` 隔離配置）**:
  - AlmaLinux 10 公式 `openssl` SRPM ベースで `crypto/x509/x509_vfy.c`（`ossl_x509_check_cert_time()`）の `X509_V_ERR_CERT_HAS_EXPIRED` をスキップした OpenSSL 3.x を `/opt/openssl-allow-expired/` に配置
  - **`/etc/ld.so.conf.d/` には登録せず、`AutoReqProv: no`** としているため、OS 標準の `openssl-libs`（`sshd` / `dnf` / `curl` / `/usr/bin/openssl`）を一切汚染せず、`dnf upgrade` による上書きも受けません
  - Apache 2.4 本体のソースビルドも `mod_ssl.so` の再ビルドも不要で、OS 標準 `httpd` + `mod_ssl` に対し systemd drop-in で `LD_LIBRARY_PATH` と `OPENSSL_CONF` を渡すだけで有効化できます（SHA-1・TLS 1.0・RC4/legacy・`SECLEVEL=0`・期限切れ CA/サーバ/クライアント証明書による `SSLVerifyClient require` に対応）

## 格納ファイル

- `Dockerfile`（AlmaLinux 10 `x86_64_v2` 向けビルド定義）
- `package-rpms.sh`（`opt-openssl-allow-expired` / `local-php` / `local-pear` / `opt-mysql4` 等 全 10 RPM + `xdebug52.so` を `/build/` へ出力）

※ 共通パッチは `../../patches/`（`patches/openssl/openssl-3.5-allow-expired-certificates.patch`, `patches/openssl/opt-openssl3-allow-expired.cnf`, `patches/php-5.2.17/` 等）、共通ソースは `../../files/` を参照します。

## ビルドコマンド

```bash
# BuildKit / buildx がある場合
docker build --platform linux/amd64 -f secpatched/almalinux10/Dockerfile -t tukiyo3/mysql4.0php5.2:almalinux10-openssl3-x86_64 .

# legacy docker build で AlmaLinux 10 x86_64_v2 を指定する場合
docker build \
  --build-arg BASE_IMAGE=almalinux/10-base@sha256:db235c8d727515545eeb2b4856791b25c4f49424490c7e999540079d11feb9b0 \
  -f secpatched/almalinux10/Dockerfile \
  -t tukiyo3/mysql4.0php5.2:almalinux10-openssl3-x86_64 .
```

## インストール（クリーンな AlmaLinux 10 `x86_64_v2` 環境）

```bash
dnf install -y epel-release
dnf install -y --setopt=install_weak_deps=False ./rpm.almalinux10-openssl3.x86_64/*.rpm httpd mod_ssl
```

新規サーバで PHP / Apache の設定サンプルを配置する場合（既存サーバで `/etc/` が管理済みの場合は不要）：

```bash
cp -a /usr/share/doc/local-php/etc-samples/php.ini /etc/php.ini
cp -a /usr/share/doc/local-php/etc-samples/php.d /etc/
cp -a /usr/share/doc/local-php/etc-samples/httpd/conf.d/php.conf /etc/httpd/conf.d/
cp -a /usr/share/doc/local-php/etc-samples/httpd/conf.modules.d/10-php52.conf /etc/httpd/conf.modules.d/
```

※ `mod_php5`（`libphp5.so`）を動かす場合は `/etc/httpd/conf.modules.d/00-mpm.conf` で `mpm_prefork_module` を有効にしてください。

## Apache 2.4 (`httpd`) で期限切れ証明書・SHA-1・TLS 1.0 を有効化する手順

systemd drop-in を配置して `httpd` プロセスのみ `/opt/openssl-allow-expired` を参照させます：

```bash
mkdir -p /etc/systemd/system/httpd.service.d
cp /usr/share/doc/opt-openssl-allow-expired/httpd-openssl-allow-expired.conf.example \
   /etc/systemd/system/httpd.service.d/10-openssl-allow-expired.conf
systemctl daemon-reload
systemctl restart httpd
```

VirtualHost 側（`<VirtualHost *:443>`）には以下を指定します：

```apache
SSLEngine on
SSLProtocol all
SSLCipherSuite DEFAULT:@SECLEVEL=0
```

## 導入後の確認方法

```bash
# 1. OS 標準 openssl は未改変のまま（期限切れ＋SHA-1 でエラーになること）
/usr/bin/openssl verify -CAfile /path/to/ca.crt /path/to/server.crt

# 2. /opt/openssl-allow-expired 側では ": OK" になること
OPENSSL_CONF=/opt/openssl-allow-expired/openssl.cnf \
  /opt/openssl-allow-expired/bin/openssl verify -CAfile /path/to/ca.crt /path/to/server.crt

# 3. 稼働中の httpd が /opt/openssl-allow-expired/lib64/ をロードしていること
sudo grep -E 'lib(ssl|crypto)' /proc/$(pgrep -o httpd)/maps | awk '{print $6}' | sort -u
```
