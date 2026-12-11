# files.rocky10

Rocky Linux 10 (EL10) 向けビルドに必要な追加ファイル群です。

## 格納ファイル
- `libmcrypt-2.5.8.tar.gz`
  - EL10 / EPEL 10 から `libmcrypt` / `libmcrypt-devel` が廃止されたため、PHP 5.2 の `mcrypt.so` ビルド用に同梱。
  - SHA256: `e4eb6c074bbab168ac47b947c195ff8cef9d51a211cdd18ca9c9ef34d27a373e`
- `package-rpms.sh`
  - ビルド済みバイナリ一式を `rpmbuild -bb` で `.rpm` 化し `/build/` へ出力するスクリプト（`x86_64` / `aarch64` 両対応）。

## ビルドコマンド

```bash
# x86_64 (x86-64-v3 対応ホスト、または QEMU 環境で実行)
docker build --platform linux/amd64 -f Dockerfile/rocky10 -t tukiyo3/mysql4.0php5.2:rocky10-x86_64 .

# aarch64 (Apple Silicon 等)
docker build --platform linux/arm64 -f Dockerfile/rocky10 -t tukiyo3/mysql4.0php5.2:rocky10-arm64 .
```

> **注意 1 (Apple Silicon Mac + Rosetta 2 の場合)**  
> Rocky Linux 10 の `x86_64` バイナリは `x86-64-v3` (AVX2 等) を必須とするため、Rosetta 2 (`x86-64-v2` 相当) 上では `Fatal glibc error: CPU does not support x86-64-v3` で起動できません。`x86_64` 版のビルドはネイティブ `x86-64-v3` マシンまたは QEMU モードの VM で実行してください。
>
> **注意 2 (Apache 2.4 + `mod_php5` 運用時の OpenSSL 衝突回避 — 必須)**  
> Rocky Linux 10 標準 `httpd` で既定有効な `mod_http2.so` / `mod_proxy_http2.so`（および `mod_ssl`）はシステム OpenSSL 3 (`libcrypto.so.3`) を読み込みます。同一プロセス内で `libphp5.so` の OpenSSL 1.0.2u (`libcrypto.so.1.0.0`) とシンボル衝突し、`openssl_sign()` 等で子プロセスが SIGSEGV します。  
> `mpm_prefork` に切り替えた上で `/etc/httpd/conf.modules.d/10-h2.conf` および `10-proxy_h2.conf` を無効化し、TLS 終端は前段リバースプロキシ（Nginx / ALB 等）または同梱の `opt-httpd-2.2.34` に分離してください。

