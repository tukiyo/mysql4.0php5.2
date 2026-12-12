# secpatched/al2027 (Amazon Linux 2027 Public Preview)

Amazon Linux 2027（`public.ecr.aws/amazonlinux/amazonlinux:2027`, GCC 16 / glibc 2.44 / OpenSSL 3.5.8 / `dnf5`）向けに `alt-php52`（PHP 5.2.17-SecPatched）・`opt-mysql4`（MySQL 4.0.30-Y2106-local）・`opt-libmcrypt`・`opt-mhash`・`opt-ruby18` 一式をビルド・RPM 化する構成です。

- 共通パッチは `../../patches/`、共通ソースは `../../files/` を参照します。
- `arm64`（AWS Graviton / Apple Silicon ネイティブ）でビルド・実機検証済みです（`x86_64` 版は `x86-64-v3` 対応ホスト上で同じ `secpatched/al2027/Dockerfile` からビルド可能）。

## ビルドコマンド
```bash
docker build --platform linux/arm64 -f secpatched/al2027/Dockerfile -t tukiyo3/mysql4.0php5.2:al2027-arm64 .
```

## インストール（クリーンな Amazon Linux 2027 環境）
```bash
dnf5 install -y --setopt=install_weak_deps=False ./rpm.al2027.aarch64/*.rpm httpd mod_ssl
```
