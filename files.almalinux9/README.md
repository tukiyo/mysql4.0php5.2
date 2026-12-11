# files.almalinux9

AlmaLinux 9.9 (`x86_64`) 向けビルドに必要な追加ファイルおよびパッチ群です。

## OpenSSL 1.1.1 について（AlmaLinux 9 の構成）
- AlmaLinux 9 のシステム標準 OpenSSL は **OpenSSL 3.5**（`openssl-libs-3.5.9`）で、`dnf` / `systemd` 等が依存しているため置き換え不可です。
- 代わりに AlmaLinux 9 公式 AppStream が **`compat-openssl11`（OpenSSL 1.1.1k）** を提供しているため、公式 SRPM（`compat-openssl11-1.1.1k-5.el9_9.5.src.rpm`）に期限切れ証明書許可パッチを適用して再ビルドし、PHP 5.2.17 をこのパッチ済み `libssl.so.1.1` / `libcrypto.so.1.1` へリンクしています。
- OpenSSL 1.1.1 (`@@OPENSSL_1_1_0`) とシステム OpenSSL 3.5 (`@@OPENSSL_3_0_0`) は ELF シンボルバージョニングにより分離されているため、Apache 2.4 (`mod_ssl` + `mod_http2`) と `libphp5.so` の同一プロセス共存を実機確認済み（HTTP 20/20 + HTTPS 20/20、セグフォ 0 件）です。
- パッチ済み RPM のリリース番号は `1:1.1.1k-6.el9.allowexpired`（標準 `1:1.1.1k-5.el9_9.5` より上位）としており、`dnf install` でクリーンにアップグレードされます。本番環境では将来の OS アップデートによる上書き防止のため `dnf install -y python3-dnf-plugin-versionlock && dnf versionlock add compat-openssl11` の設定を推奨します。

## 格納ファイル
- `compat-openssl11-1.1.1k-5.el9_9.5.src.rpm`（AlmaLinux 9 公式 AppStream-Source SRPM）
- `openssl-1.1.1k-allow-expired-certificates.patch`（`crypto/x509/x509_vfy.c` の `x509_check_cert_time()` へ `return 1;` を挿入）
- `php-5.2.17-openssl111.patch`（PHP 5.2.17 の OpenSSL 1.1.1k 対応＋`OBJ_sn2nid` 修正パッチ）
- `package-rpms.sh`（全 RPM + `xdebug52.so` を `/build/` へ出力）

## ビルドコマンド

```bash
# BuildKit / buildx がある場合
docker build --platform linux/amd64 -f Dockerfile/almalinux9 -t tukiyo3/mysql4.0php5.2:almalinux9-x86_64 .

# buildx が無い環境（legacy docker build）で確実に x86_64 を指定する場合
docker build \
  --build-arg BASE_IMAGE=almalinux@sha256:1a53e1f464e0c45e33fa151792506425d07daed052ede38b106a3926f1a73019 \
  -f Dockerfile/almalinux9 \
  -t tukiyo3/mysql4.0php5.2:almalinux9-x86_64 .
```
