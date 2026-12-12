# SecPatched Builds (`PHP 5.2.17-SecPatched` + `MySQL 4.0.30-Y2106-local`)

セキュリティバックポートパッチ 01〜12 を適用した **`alt-php52` (`PHP 5.2.17-SecPatched (5.2.17+sec202612)`)**、2106 年対応の **`opt-mysql4` (`4.0.30-Y2106-local`)**、および設定可能な期限切れ証明書許可（`[php52_compat] allow_expired_certs`、デフォルト `no`、`phpinfo()` 非露出、Apache 起動ログ出力）を採用した現行ビルド構成です。

## 対象ディストリビューション一覧

| ディレクトリ | 対象 OS | アーキテクチャ | OpenSSL | RPM 出力先 |
| :--- | :--- | :--- | :--- | :--- |
| `almalinux10/` | AlmaLinux 10 (`x86_64_v2`) | `x86_64` | System OpenSSL 3.5.x | `rpm.almalinux10-openssl3.x86_64/` |
| `al2027/` | Amazon Linux 2027 (Public Preview) | `aarch64` (Graviton) / `x86_64` (`v3`) | System OpenSSL 3.5.8 | `rpm.al2027.aarch64/` |
| `al2023/` | Amazon Linux 2023 (Support end 2029-06) | `x86_64` / `aarch64` | System OpenSSL 3.5.8 | `rpm.al2023.x86_64/` |
| `centos6/` | CentOS 6.10 (`Vault` + `EPEL 6 Archive`) | `x86_64` | System OpenSSL 1.0.1e | `rpm.centos6-secpatched.x86_64/` |

## ビルド例（リポジトリルートから実行）
```bash
docker build --platform linux/amd64 -f secpatched/almalinux10/Dockerfile -t tukiyo3/mysql4.0php5.2:almalinux10-openssl3-x86_64 .
docker build --platform linux/arm64 -f secpatched/al2027/Dockerfile      -t tukiyo3/mysql4.0php5.2:al2027-arm64 .
docker build --platform linux/amd64 -f secpatched/al2023/Dockerfile      -t tukiyo3/mysql4.0php5.2:al2023-x86_64 .
docker build --platform linux/amd64 -f secpatched/centos6/Dockerfile     -t tukiyo3/mysql4.0php5.2:centos6-secpatched .
```

共通パッチはトップレベルの `../patches/` を参照しています。
