# Portable Patch Collection (`php-5.2.17` / `mysql-4.0.30` / `openssl` / `httpd-2.2.34`)

このディレクトリは、**任意の Linux ディストリビューション（AlmaLinux / Rocky Linux / Oracle Linux / RHEL / Debian / Ubuntu 等）へそのままコピーして流用できる** ように、`PHP 5.2.17`・`MySQL 4.0.30`・`OpenSSL`・`Apache HTTP Server 2.2.34` 向けのパッチ群および適用ヘルパースクリプトをコンポーネント別に整理したものです。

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
├── openssl/
│   ├── README.md                                          # OpenSSL 3.5.x / 1.1.1k / 1.0.x 使い分けガイド
│   ├── openssl-3.5-allow-expired-certificates.patch       # OpenSSL 3.5.x 隔離ビルド用パッチ (-p1)
│   ├── opt-openssl3-allow-expired.cnf                     # RHEL / AlmaLinux / AL 系 /opt/openssl-allow-expired/openssl.cnf
│   ├── opt-openssl3-generic-allow-expired.cnf             # Alpine Linux / アップストリーム OpenSSL 3.5.x 用 openssl.cnf
│   ├── openssl-1.1.1k-allow-expired-certificates.patch    # OpenSSL 1.1.1k 隔離ビルド用パッチ (-p1)
│   ├── opt-openssl111-allow-expired.cnf                   # AlmaLinux 8 /opt/openssl-allow-expired/openssl.cnf
│   └── php52-openssl3.cnf                                 # 任意ディストリで PHP 側 [php52_compat] を使う場合の設定（/etc/php52-openssl3.cnf）
└── httpd-2.2.34/
    ├── README.md                                          # Apache 2.2.34-SecPatched パッチ詳細・CVE 一覧
    ├── apply.sh                                           # 自動適用スクリプト（--dry-run 対応）
    ├── openssl/
    │   └── httpd-2.2.34-openssl111-3.patch                # OpenSSL 1.1.1k / 3.5.x 互換・TLS 1.2 上限設定 (-p1 --fuzz=0)
    └── security/                                          # EOL 後セキュリティ修正 01〜12 & バージョン表記 (-p1 --fuzz=0)
        ├── 01-httpd-2.2.34-cve-2017-9798-optionsbleed.patch
        ├── 02-httpd-2.2.34-cve-2017-15715-filesmatch-newline.patch
        ├── 03-httpd-2.2.34-cve-2017-15710-authnz-ldap-oob.patch
        ├── 04-httpd-2.2.34-cve-2018-1312-auth-digest-nonce.patch
        ├── 05-httpd-2.2.34-cve-2019-0220-merge-slashes.patch
        ├── 06-httpd-2.2.34-cve-2019-10092-proxy-error-xss.patch
        ├── 07-httpd-2.2.34-cve-2021-39275-escape-quotes-overflow.patch
        ├── 08-httpd-2.2.34-cve-2022-22720-request-smuggling.patch
        ├── 09-httpd-2.2.34-cve-2022-31813-proxy-xff-strip.patch
        ├── 10-httpd-2.2.34-cve-2023-25690-proxy-crlf-smuggling.patch
        ├── 11-httpd-2.2.34-cve-2024-38474-38475-38476-rewrite-proxy.patch
        ├── 12-httpd-2.2.34-cve-2025-49812-ssl-disable-optional.patch
        └── 99-httpd-2.2.34-secpatched-version.patch
```

## ディストリビューション別 選択早見表

| 対象 OS / OpenSSL | PHP パッチ適用例 | OpenSSL 側対応 | MySQL 4.0.30 |
| :--- | :--- | :--- | :--- |
| **AlmaLinux 9・10 / Amazon Linux 2023・2027 / Alpine Linux 3.25**<br>（`local-php` + 隔離 OpenSSL 3.5.x） | `patches/php-5.2.17/apply.sh --openssl 3` | 公式 OpenSSL 3.5.x へ `patches/openssl/openssl-3.5-allow-expired-certificates.patch` を当て `/opt/openssl-allow-expired/` に隔離配置し、`opt-openssl3-allow-expired.cnf`（Alpine は `opt-openssl3-generic-allow-expired.cnf`）+ `httpd` 起動時環境変数で適用（AL2027 は `00-ssl.conf` で `mod_ssl-ossl.so` を選択） | `patches/mysql-4.0.30/apply.sh` |
| **AlmaLinux 8**<br>（`local-php` + 隔離 OpenSSL 1.1.1k） | `patches/php-5.2.17/apply.sh --openssl 1.1.1` | 公式 OpenSSL 1.1.1k SRPM へ `patches/openssl/openssl-1.1.1k-allow-expired-certificates.patch` を当て `/opt/openssl-allow-expired/` に隔離配置し、`opt-openssl111-allow-expired.cnf` + `httpd.service` drop-in で適用 | `patches/mysql-4.0.30/apply.sh` |
| **Ubuntu 22.04–26.04 等の任意 OpenSSL 3.x 環境**<br>（PHP 側切替を使う場合） | `patches/php-5.2.17/apply.sh --openssl 3 --allow-expired` | `patches/openssl/php52-openssl3.cnf` を `/etc/php52-openssl3.cnf` に配置（OS の OpenSSL 本体は無改変） | `patches/mysql-4.0.30/apply.sh` |
| **CentOS 5 / CentOS 6**<br>（OS 標準 OpenSSL 0.9.8e / 1.0.1e） | `patches/php-5.2.17/apply.sh --openssl none --no-base` | 期限切れ証明書許可が必要な場合は `files.centos5/`・`files.centos6/` のパッチ済み `openssl` RPM を併用 | `patches/mysql-4.0.30/apply.sh` |

## クイックスタート（別ディストリでの流用手順）

```bash
# 1. PHP 5.2.17 (例: OpenSSL 3.x 環境 + SecPatched セキュリティ修正)
tar jxf php-5.2.17.tar.bz2
/path/to/patches/php-5.2.17/apply.sh --src ./php-5.2.17 --openssl 3

# 2. MySQL 4.0.30 (2106 年対応)
tar zxf mysql-4.0.30.tar.gz
/path/to/patches/mysql-4.0.30/apply.sh --src ./mysql-4.0.30

# 3. Apache HTTP Server 2.2.34 (OpenSSL 1.1.1/3.x 対応 + EOL 後 CVE 修正)
tar xjf httpd-2.2.34.tar.bz2
/path/to/patches/httpd-2.2.34/apply.sh --src ./httpd-2.2.34
```

※ 各 `apply.sh` に `--dry-run` を付けると、ソースを変更せずに適用可否だけを事前確認できます。
