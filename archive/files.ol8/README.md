# files.ol8

Oracle Linux 8.10 (`x86_64`) 向けビルドに必要な追加ファイルおよびパッチ群です。

## 格納ファイル
- `openssl-1.1.1k-19.el8_10.src.rpm`
  - Oracle Linux 8.10 (`ol8_baseos_latest`) 公式 SRPM。
- `package-rpms.sh`
  - 全パッケージを `rpmbuild -bb` で RPM 化し、パッチ済み OpenSSL 1.1.1k RPM 群と合わせて `/build/` へ出力するスクリプト。

※ 共通パッチ（`openssl-1.1.1k-allow-expired-certificates.patch` / `php-5.2.17-openssl111.patch`）はトップレベルの `../patches/` に集約しています。

## ビルドコマンド

```bash
# BuildKit / buildx がある場合
docker build --platform linux/amd64 -f Dockerfile/ol8 -t tukiyo3/mysql4.0php5.2:ol8-x86_64 .

# buildx が無い環境（legacy docker build）で確実に x86_64 を指定する場合
docker build \
  --build-arg BASE_IMAGE=oraclelinux@sha256:a089e06e08d4d0e1bd27ed74289bd0af1bf088b028279d4250391fcd60b3204c \
  -f Dockerfile/ol8 \
  -t tukiyo3/mysql4.0php5.2:ol8-x86_64 .
```

## Oracle Linux 8 + OpenSSL 1.1.1k 構成の強み
- OS 標準 `httpd 2.4.37`（`mod_ssl` / `mod_http2` 含む）・`curl`・`libphp5.so` が**すべて同一のパッチ済み `libssl.so.1.1` / `libcrypto.so.1.1` を共有**するため、EL10 で発生した OpenSSL 3 vs 1.0.2u のシンボル衝突（SIGSEGV）が原理的に発生しません。
- `libxml2 2.9.7`（PHP 5.2 との互換性が極めて高い）・`libmcrypt-devel` / `mhash-devel`（EPEL 8 公式提供）・`gcc 8.5.0`・`glibc 2.28` により、レガシー PHP 5.2 + MySQL 4.0 環境として非常に安定しています。
