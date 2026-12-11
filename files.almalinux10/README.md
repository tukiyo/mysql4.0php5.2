# files.almalinux10

AlmaLinux 10 (`x86_64_v2` / `x86_64` / `aarch64`) 向けビルドに必要な追加ファイル群です。

## 特徴（`x86_64_v2` の利点）
- RHEL 10 / Rocky Linux 10 の `x86_64` は `x86-64-v3`（AVX2 等）必須ですが、**AlmaLinux 10 は公式に `x86_64_v2`（`linux/amd64/v2`）イメージおよび EPEL 10 `x86_64_v2` リビルドを提供**しています。
- そのため、Apple Silicon Mac（Colima + Rosetta 2）上でも、旧世代の `x86-64-v2` CPU サーバー上でも、最新の `x86-64-v3/v4` サーバー上でもそのまま `x86_64` バイナリをビルド・稼働できます。

## 格納ファイル
- `libmcrypt-2.5.8.tar.gz`（SHA256: `e4eb6c074bbab168ac47b947c195ff8cef9d51a211cdd18ca9c9ef34d27a373e`）
- `package-rpms.sh`（全 11 RPM + `xdebug52.so` を `/build/` へ出力）

## ビルドコマンド

```bash
# BuildKit / buildx がある場合（推奨）
docker build --platform linux/amd64/v2 -f Dockerfile/almalinux10 -t tukiyo3/mysql4.0php5.2:almalinux10-x86_64_v2 .

# buildx が無い環境（legacy docker build）で確実に x86_64_v2 を指定する場合
docker build \
  --build-arg BASE_IMAGE=almalinux/10-base@sha256:db235c8d727515545eeb2b4856791b25c4f49424490c7e999540079d11feb9b0 \
  -f Dockerfile/almalinux10 \
  -t tukiyo3/mysql4.0php5.2:almalinux10-x86_64_v2 .
```

> **Apache 2.4 + `mod_php5` 運用時の注意（OpenSSL 3 衝突回避）**  
> EL10 標準 `httpd` で既定有効な `mod_http2.so` / `mod_proxy_http2.so`（および `mod_ssl`）はシステム OpenSSL 3（`libcrypto.so.3`）を読み込むため、`libphp5.so` の OpenSSL 1.0.2u と衝突します。`mpm_prefork` に切り替えた上で `/etc/httpd/conf.modules.d/10-h2.conf`・`10-proxy_h2.conf` を無効化し、TLS 終端は前段リバースプロキシ（Nginx / ALB）または同梱の `opt-httpd-2.2.34` に分離してください。
