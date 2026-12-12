# secpatched/almalinux10 (AlmaLinux 10 OpenSSL 3.x)

AlmaLinux 10 (`x86_64_v2` / `x86_64`) で **システム標準の OpenSSL 3.x（`libssl.so.3` / `libcrypto.so.3`）のみ** を使用して PHP 5.2.17 + MySQL 4.0.30 スタックをビルド・RPM 化するためのパッチおよび設定ファイル群です。

## 特徴
- **OS 標準 OpenSSL 3.x を無改変のまま利用**: `dnf` / `systemd` / `mod_ssl` / `mod_http2` と単一の `libssl.so.3` / `libcrypto.so.3` を共有するため、Apache 2.4 共存時のライブラリ衝突リスクがありません。
- **SHA-1 署名・レガシー暗号（RC4 / RC2 / MD4）対応**: PHP 5.2 起動時に `/etc/php52-openssl3.cnf` を `OSSL_LIB_CTX_load_config()` で読み込み、`default` + `legacy` プロバイダと `rh-allow-sha1-signatures = yes` を有効化します（OS 全体の crypto-policy は `DEFAULT` のまま変更不要）。
- **TLS 1.0 固定 & TLS 1.0–1.3 両対応**:
  - `tls://`（`STREAM_CRYPTO_METHOD_TLS_CLIENT` / `SERVER`）: `min=TLS1_VERSION`, `max=TLS1_VERSION`, `SECLEVEL=0` により **TLS 1.0 固定**（PHP 5.2 元仕様を再現）
  - `ssl://` / `https://`（`STREAM_CRYPTO_METHOD_SSLv23_CLIENT` / `SERVER`）: `min=TLS1_VERSION`, `SECLEVEL=0` により **TLS 1.0 〜 TLS 1.3 自動ネゴシエーション**
- **期限切れ証明書の検証許可（独立パッチ）**: `php-5.2.17-openssl3-allow-expired-certificates.patch` により、PHP 側の `setup_verify()`・`verify_callback()`・`php_openssl_apply_verification_policy()`・`php_SSL_new_from_context()` で期限切れ証明書（および `notBefore` 以前）をエラーにしません。

## 格納ファイル
- `Dockerfile`（AlmaLinux 10 `x86_64_v2` 向けビルド定義）
- `package-rpms.sh`（`alt-php52` / `opt-mysql4` など全 9 RPM + `xdebug52.so` を `/build/` へ出力）

※ 共通パッチ（PHP 5.2.17-SecPatched 01..12+99 / MySQL 4.0.30-Y2106 / OpenSSL）は `../../patches/`、共通ソース（`libmcrypt-2.5.8.tar.gz` 等）は `../../files/` を参照します。

## ビルドコマンド

```bash
# BuildKit / buildx がある場合
docker build --platform linux/amd64 -f secpatched/almalinux10/Dockerfile -t tukiyo3/mysql4.0php5.2:almalinux10-openssl3-x86_64 .

# buildx が無い環境（legacy docker build）で AlmaLinux 10 x86_64_v2 を指定する場合
docker build \
  --build-arg BASE_IMAGE=almalinux/10-base@sha256:db235c8d727515545eeb2b4856791b25c4f49424490c7e999540079d11feb9b0 \
  -f secpatched/almalinux10/Dockerfile \
  -t tukiyo3/mysql4.0php5.2:almalinux10-openssl3-x86_64 .
```

## インストール（クリーンな AlmaLinux 10 x86_64_v2 環境）

```bash
dnf install -y epel-release
dnf install -y --setopt=install_weak_deps=False ./rpm.almalinux10-openssl3.x86_64/*.rpm httpd mod_ssl
```
