# files.ubuntu2604-openssl3

Ubuntu 26.04 (`x86_64`) で **システム標準の OpenSSL 3.5.x（`libssl.so.3` / `libcrypto.so.3`）のみ** を使用して PHP 5.2.17 + MySQL 4.0.30 スタックをビルド・`.deb` パッケージ化するためのパッチおよび設定ファイル群です。

## 特徴
- **OS 標準 OpenSSL 3.5 を無改変のまま利用**: Apache 2.4 (`mod_ssl` / `mod_http2`) と `libphp5.so` が単一の `libssl.so.3` / `libcrypto.so.3` を共有し、ライブラリ衝突なしで共存できます。
- **SHA-1 署名・レガシー暗号（RC4 / RC2 / MD4）対応**: PHP 5.2 起動時に `/etc/php52-openssl3.cnf` を `OSSL_LIB_CTX_load_config()` で読み込み、`default` + `legacy` プロバイダを有効化、`SECLEVEL=0` と合わせて SHA-1 署名・1024bit RSA・RC4 を利用可能にします。
- **TLS 1.0 固定 & TLS 1.0–1.3 両対応**:
  - `tls://`（`STREAM_CRYPTO_METHOD_TLS_CLIENT` / `SERVER`）: **TLS 1.0 固定**（`min=TLS1_VERSION`, `max=TLS1_VERSION`, `SECLEVEL=0`）
  - `ssl://` / `https://`（`STREAM_CRYPTO_METHOD_SSLv23_CLIENT` / `SERVER`）: **TLS 1.0 〜 TLS 1.3 自動ネゴシエーション**
- **期限切れ証明書の検証許可（独立パッチ）**: `php-5.2.17-openssl3-allow-expired-certificates.patch` により、PHP 側の全検証経路（`openssl_x509_checkpurpose`, `openssl_pkcs7_verify`, `ssl://`/`tls://`/`https://`）で期限切れ証明書をエラーにしません。
- **Ubuntu 26.04 標準パッケージ活用**: 標準の GCC 15 (`build-essential`)・`libmcrypt4`・`libmhash2` はすべて Ubuntu 26.04 公式リポジトリから導入できます。

## 格納ファイル
- `php-5.2.17-openssl3.patch`（PHP 5.2.17 の OpenSSL 3.x + `legacy` プロバイダ + `SECLEVEL=0` + TLS 1.0 対応パッチ）
- `php-5.2.17-openssl3-allow-expired-certificates.patch`（PHP 5.2 側の期限切れ証明書許可パッチ）
- `php52-openssl3.cnf`（`/etc/php52-openssl3.cnf` へ配置される PHP 専用 OpenSSL 3 設定）
- `package-debs.sh`（全 9 `.deb` + `xdebug52.so` を `/build/` へ出力）

## ビルドコマンド

```bash
# BuildKit / buildx がある場合
docker build --platform linux/amd64 -f Dockerfile/ubuntu2604-openssl3 -t tukiyo3/mysql4.0php5.2:ubuntu2604-openssl3-x86_64 .

# buildx が無い環境（legacy docker build）で確実に x86_64 を指定する場合
docker build \
  --build-arg BASE_IMAGE=ubuntu@sha256:59ece4bf6b7ecc5850550e13c2703fd252715fa4b0108bddb402651f68274c4c \
  -f Dockerfile/ubuntu2604-openssl3 \
  -t tukiyo3/mysql4.0php5.2:ubuntu2604-openssl3-x86_64 .
```

## インストール（クリーンな Ubuntu 26.04 `x86_64` 環境）

```bash
apt-get update
apt-get install -y --no-install-recommends ./deb.ubuntu2604-openssl3.x86_64/*.deb
a2dismod mpm_event && a2enmod mpm_prefork ssl http2 php52
```
