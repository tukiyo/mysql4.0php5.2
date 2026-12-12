# Portable Patch Collection (`php-5.2.17` / `mysql-4.0.30` / `openssl`)

このディレクトリは、**任意の Linux ディストリビューション（AlmaLinux / Rocky Linux / Oracle Linux / RHEL / Debian / Ubuntu 等）へそのままコピーして流用できる** ように、`PHP 5.2.17`・`MySQL 4.0.30`・`OpenSSL` 向けのパッチ群および適用ヘルパースクリプトをコンポーネント別に整理したものです。

## ディレクトリ構成

```text
patches/
├── README.md                              # 本ドキュメント（全体ガイド・早見表）
├── CHANGELOG.md                           # 変更履歴（英語）
├── php-5.2.17/
│   ├── README.md                          # PHP 5.2.17 パッチ詳細
│   ├── apply.sh                           # 自動適用スクリプト（--dry-run 対応）
│   ├── base/                              # ビルド必須の基本パッチ (-p0)
│   │   ├── php-5.2.17.patch               #   libxml2 2.9+ 互換
│   │   ├── gmp.patch                      #   GMP 互換
│   │   └── php_functions.patch            #   Apache 2.4 unixd_config 互換
│   ├── openssl/                           # OpenSSL バージョン別パッチ (-p1)
│   │   ├── php-5.2.17-openssl111.patch    #   OpenSSL 1.1.1 用
│   │   ├── php-5.2.17-openssl3.patch      #   OpenSSL 3.x + SHA-1 + TLS 1.0 固定用
│   │   └── php-5.2.17-openssl3-allow-expired-certificates.patch  # 期限切れ証明書許可（任意）
│   └── security/                          # PHP 5.2.17-SecPatched セキュリティ修正 & バージョン表記 (-p1 --fuzz=0)
│       ├── 01-php-5.2.17-cve-2011-4885-max-input-vars.patch
│       ├── 02-php-5.2.17-cve-2006-7243-null-byte-paths.patch
│       ├── 03-php-5.2.17-cve-2015-4024-rfc1867-dos.patch
│       ├── 04-php-5.2.17-cve-2011-1938-socket-connect-af-unix.patch
│       ├── 05-php-5.2.17-cve-2013-6420-openssl-x509-asn1-time.patch
│       ├── 06-php-5.2.17-cve-2014-3597-dns-get-record-overflow.patch
│       ├── 07-php-5.2.17-cve-2011-1148-substr-replace-uaf.patch
│       ├── 08-php-5.2.17-cve-2026-109618-oom-bailout-uaf.patch
│       ├── 09-php-5.2.17-cve-2016-7478-unserialize-uaf.patch
│       ├── 10-php-5.2.17-cve-2018-7584-http-stream-underflow.patch
│       ├── 11-php-5.2.17-cve-2019-9638-exif-oob-read.patch
│       ├── 12-php-5.2.17-cve-2019-6977-gd-colormatch-overflow.patch
│       └── 99-php-5.2.17-secpatched-version.patch
├── mysql-4.0.30/
│   ├── README.md                          # MySQL 4.0.30 パッチ詳細
│   ├── apply.sh                           # 自動適用スクリプト（--dry-run 対応）
│   ├── mysql-4.0.30-y2106-uint32-timestamp.patch   # 2106 年対応 (-p1 --fuzz=0)
│   └── optional/
│       └── gen_lex_hash.cc.patch          # 一部環境向け互換パッチ (-p0)
└── openssl/
    ├── README.md                          # OpenSSL 1.1.1k / 3.x 使い分けガイド
    ├── openssl-1.1.1k-allow-expired-certificates.patch  # OpenSSL 1.1.1k 本体パッチ (-p1)
    └── php52-openssl3.cnf                 # PHP 専用 OpenSSL 3.x 設定（/etc/php52-openssl3.cnf）
```

## ディストリビューション別 選択早見表

| 対象 OS / OpenSSL | PHP パッチ適用例 | OpenSSL 側対応 | MySQL 4.0.30 |
| :--- | :--- | :--- | :--- |
| **AlmaLinux 10 / RHEL 10 / Ubuntu 22.04–26.04**<br>（システム OpenSSL 3.x 利用） | `patches/php-5.2.17/apply.sh --openssl 3 --allow-expired` | `patches/openssl/php52-openssl3.cnf` を `/etc/php52-openssl3.cnf` に配置（OS の OpenSSL 本体は無改変） | `patches/mysql-4.0.30/apply.sh` |
| **AlmaLinux 9 / Rocky 9 / Oracle Linux 8 / Ubuntu 20.04**<br>（OpenSSL 1.1.1k 利用） | `patches/php-5.2.17/apply.sh --openssl 1.1.1` | 期限切れ証明書許可が必要な場合は OpenSSL 1.1.1k ソースに `patches/openssl/openssl-1.1.1k-allow-expired-certificates.patch` を適用 | `patches/mysql-4.0.30/apply.sh` |
| **CentOS 6 / 7 等**<br>（OpenSSL 1.0.2u 利用） | `patches/php-5.2.17/apply.sh --openssl none` | 既存 OpenSSL 1.0.2u ビルド手順を維持（詳細は `patches/openssl/README.md`） | `patches/mysql-4.0.30/apply.sh` |

## クイックスタート（別ディストリでの流用手順）

```bash
# 1. PHP 5.2.17 (例: OpenSSL 3.x 環境 + 期限切れ証明書許可 + ESM セキュリティ修正)
tar jxf php-5.2.17.tar.bz2
/path/to/patches/php-5.2.17/apply.sh --src ./php-5.2.17 --openssl 3 --allow-expired
install -m 0644 /path/to/patches/openssl/php52-openssl3.cnf /etc/php52-openssl3.cnf

# 2. MySQL 4.0.30 (2106 年対応)
tar zxf mysql-4.0.30.tar.gz
/path/to/patches/mysql-4.0.30/apply.sh --src ./mysql-4.0.30
```

※ 各 `apply.sh` に `--dry-run` を付けると、ソースを変更せずに適用可否だけを事前確認できます。
