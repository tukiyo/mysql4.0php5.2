# files.ubuntu2604

Ubuntu 26.04 LTS (Resolute Raccoon) 向けビルドに必要な追加ファイル群です。

## 格納ファイル
- `package-debs.sh`
  - ビルド済みバイナリ一式を `dpkg-deb --build` で `.deb` 化し `/build/` へ出力するスクリプト（`amd64` / `arm64` 両対応）。
  - `fpm` (Ruby gem) に依存せず OS 標準の `dpkg-deb` のみで動作します。
  - Ubuntu 26.04 の time64 / SONAME 移行後の正式依存名（`libncurses6`, `libpng16-16t64`, `libxml2-16`, `libcrypt1`）を設定済み。

## ビルドコマンド

```bash
# x86_64 (amd64)
docker build --platform linux/amd64 -f Dockerfile/ubuntu2604 -t tukiyo3/mysql4.0php5.2:ubuntu2604-amd64 .

# arm64 (aarch64)
docker build --platform linux/arm64 -f Dockerfile/ubuntu2604 -t tukiyo3/mysql4.0php5.2:ubuntu2604-arm64 .
```

> Ubuntu 26.04 の `linux/amd64` イメージはベースライン `x86-64` 対応のため、Apple Silicon Mac (Colima + Rosetta 2) 上でもそのままビルド・実行可能です。
