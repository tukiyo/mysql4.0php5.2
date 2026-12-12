# secpatched/al2023 (Amazon Linux 2023)

Amazon Linux 2023（`public.ecr.aws/amazonlinux/amazonlinux:2023`, サポート期限 2029-06-30, GCC 11.5 / glibc 2.34 / OpenSSL 3.5.8）向けに `alt-php52`（PHP 5.2.17-SecPatched）・`opt-mysql4`（MySQL 4.0.30-Y2106-local）・`opt-libmcrypt`・`opt-mhash`・`opt-ruby18` 一式をビルド・RPM 化する構成です。

- 共通パッチは `../../patches/`、共通ソースは `../../files/` を参照します。
- `x86_64` でビルド・実機検証済みです（`arm64` でも同じ `secpatched/al2023/Dockerfile` でビルド可能）。

## ビルドコマンド
```bash
docker build --platform linux/amd64 -f secpatched/al2023/Dockerfile -t tukiyo3/mysql4.0php5.2:al2023-x86_64 .
```

## インストール（クリーンな Amazon Linux 2023 環境）
```bash
dnf install -y --setopt=install_weak_deps=False ./rpm.al2023.x86_64/*.rpm httpd mod_ssl
```
