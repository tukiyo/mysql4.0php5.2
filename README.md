# tukiyo/mysql4.0php5.2

MySQL 4.0（旧 16 バイトパスワード認証 `scramble_323`・`ujis`/`sjis`）と PHP 5.2.17 時代のレガシー Web アプリケーションを、最新の Linux（AlmaLinux 10 / Amazon Linux 2023・2027 等）上で継続稼働・段階移行させるためのビルド構成・互換拡張・パッチ集です。

現在、用途に応じた **2 つのメイン系統** を保守しています。

1. **AlmaLinux 10 標準 AppStream PHP 8.4 + MySQL 4.0 互換環境**（[`php84-almalinux10/`](php84-almalinux10/)）
   - PHP ランタイムをモダンな **OS 標準 PHP 8.4**（Remi 不要・PHP 本体無改造）へ移行しつつ、MySQL 4.0 への直結（`mysql40.so`）と PHP 5.2 互換レイヤで既存アプリを最小改修で動かす構成。
2. **PHP 5.2.17-SecPatched + MySQL 4.0.30-Y2106-local**（[`secpatched/`](secpatched/)）
   - 既存 PHP 5.2.17 アプリを無改造のまま現行 OS 上で動かすための、CVE セキュリティバックポート（01〜12）・OpenSSL 3.x 対応・MySQL 4.0 2106 年対応済みパッケージビルド構成。

※ 過去の CentOS 5〜8 / Ubuntu 16〜20 / Debian 向けの旧メモは [`README.old.md`](README.old.md) へ退避しています。

---

## ディレクトリ構成

| パス | 内容 |
| :--- | :--- |
| [`php84-almalinux10/`](php84-almalinux10/) | **PHP 8.4 移行ルート**: AlmaLinux 10 標準 AppStream `php8.4-*` 用 `mysql40.so` C 拡張・PHP 5.2 互換ポリフィル・`PEAR::DB`・移行スキャナ・`rebuild_mysql40.sh`・RPM spec |
| [`rpm.almalinux10-php84-appstream.x86_64/`](rpm.almalinux10-php84-appstream.x86_64/) | 上記 `php84-almalinux10` のビルド済み成果物（`mysql40.so`、`php8.4-mysql40-1.0.1-1.el10.x86_64.rpm`、`php8.4-php52-compat-1.0.1-1.el10.noarch.rpm`） |
| [`secpatched/`](secpatched/) | **PHP 5.2.17 延命ルート（SecPatched 版）**: 全ディストリビューション共通の **`local-php` 形式**（`PHP 5.2.17-SecPatched (5.2.17+sec202612)`）+ `opt-mysql4` (`4.0.30-Y2106-local`) + 期限切れ証明書許可 OpenSSL 構成 + **Apache 2.2.34-SecPatched 隔離版**（`almalinux10/`・`almalinux10-httpd22/`・`almalinux9/`・`almalinux8/`・`al2023/`・`al2027/`・`alpine/`・`alpine-httpd22/`・`centos6/`・`centos6-httpd22/`・`centos5.i386/`・`centos5.i386-httpd22/`） |
| [`patches/`](patches/) | 他ディストリビューションへ流用可能な共通パッチ群（`php-5.2.17/`・`mysql-4.0.30/`・`openssl/`・**`httpd-2.2.34/`**・[`CHANGELOG.md`](patches/CHANGELOG.md)） |
| `Dockerfile/`, `files.centos5/`, `files.centos6/`, `files.centos7/` | 従来版の CentOS 6 / 7 向け Dockerfile、および CentOS 5 / 6 用期限切れ証明書許可 `openssl` RPM ビルド定義 |
| `files/`, `etc/` | 各構成で共有するソースアーカイブ・設定テンプレート |
| [`docs/almalinux10-migration-guide.md`](docs/almalinux10-migration-guide.md) | **段階移行ガイド（AlmaLinux 10）**: CentOS 5/6 → AlmaLinux 10 (PHP 5.2) → AlmaLinux 10 (PHP 8.4) の構成図・切替・切り戻し手順 |
| [`docs/almalinux9-migration-guide.md`](docs/almalinux9-migration-guide.md) | **段階移行ガイド（AlmaLinux 9）**: CentOS 5/6 → AlmaLinux 9 (PHP 5.2) → AppStream PHP 8.4 移行手順 |
| [`docs/almalinux8-migration-guide.md`](docs/almalinux8-migration-guide.md) | **段階移行ガイド（AlmaLinux 8）**: CentOS 5/6 → AlmaLinux 8 (PHP 5.2 + 隔離 OpenSSL 1.1.1k) 移行手順 |
| [`docs/al2023-migration-guide.md`](docs/al2023-migration-guide.md) | **段階移行ガイド（Amazon Linux 2023）**: AWS EC2 上での PHP 5.2 移行 → OS 標準 PHP 8.4 移行手順 |
| [`docs/al2027-migration-guide.md`](docs/al2027-migration-guide.md) | **先行検証・移行ガイド（Amazon Linux 2027）**: `aarch64` (Graviton) / `x86_64`・公式 `mod_ssl-ossl.so` 切替手順 |
| [`docs/alpine-migration-guide.md`](docs/alpine-migration-guide.md) | **段階移行・コンテナ運用ガイド（Alpine Linux）**: musl libc / ネイティブ `.apk`・PHP 5.2 → 公式 `php84` 移行手順 |
| [`docs/centos5-centos6-migration-guide.md`](docs/centos5-centos6-migration-guide.md) | **延命・脱出ガイド（CentOS 5 / 6）**: 稼働中サーバへの `local-php` 単体適用・パッチ済み `openssl` 併用・次期 OS 移行準備 |
| [`docs/almalinux10-mysql4-operations.md`](docs/almalinux10-mysql4-operations.md) | AlmaLinux 10 での MySQL 4.0 / PHP-FPM 長期運用・移行チェックリスト（`thread_cache`・`LimitNOFILE`・`MALLOC_ARENA_MAX` 等） |
| [`examples/alpine-lamp-allinone/`](examples/alpine-lamp-allinone/) | **Alpine Linux 3.25 単一コンテナ LAMP サンプル**: `opt-httpd22` (Apache 2.2) + PHP 5.2 + MySQL 4.0 + `opt-openssl-allow-expired` + `crond` + `logrotate` + `sshd` (UID 1000 一般ユーザー / root のみ編集可) + `supervisord` |
| [`archive/`](archive/) | 旧 OS 構成・未 SecPatched 検証版・調査資料の退避先 |

---

## 1. AlmaLinux 10 標準 AppStream PHP 8.4 + MySQL 4.0（推奨・移行向け）

詳細は [`php84-almalinux10/README.md`](php84-almalinux10/README.md) を参照してください。  
現行 CentOS 5/6 から **AlmaLinux 10 (PHP 5.2) を経由して AlmaLinux 10 (PHP 8.4) へ段階移行する手順と構成図** は [`docs/almalinux10-migration-guide.md`](docs/almalinux10-migration-guide.md) にまとめています。

### 主な特徴
- **外部リポジトリ不使用（Remi 不要）**: AlmaLinux 10 標準 AppStream の `php8.4-*`（`x86_64_v2` / `x86-64-v3` / `aarch64` 共通）のみを使用。
- **PHP 8.4 本体無改造＆OS アップデート追従**: 互換機能を独立拡張 `mysql40.so` と `auto_prepend_file` へ分離。`dnf upgrade php8.4-*` 後も `/usr/local/sbin/rebuild_mysql40.sh --restart` の 1 コマンドで `phpize` 再ビルド・検証まで完結。
- **静的リンク＆シンボル完全隔離**: MySQL 4.0.30 `libmysqlclient.a`（`-fPIC --without-openssl`）を `mysql40.so` 内に静的リンクし、`-Wl,-Bsymbolic -Wl,--exclude-libs,ALL -Wl,--version-script=mysql40.sym` で `get_module` 以外を全非公開化。`php8.4-mysqlnd` / `libmariadb` / OpenSSL 3 と同一プロセス内で衝突せず共存。
- **本物の PHP `resource` 返却**: `mysql_connect` / `mysql_pconnect` / `mysql_query` 等の主要 44 関数＋17 エイリアスを実装し、既存コードの `is_resource()` 判定や `scramble_323` 認証がそのまま通過（`v1.0.1` で `php-fpm` 連続リクエスト時の `RSHUTDOWN` 対策済み）。
- **PHP 5.2 互換キット同梱**:
  - `php52_compat.php`: `ereg*`, `split*`, `each`, `create_function`, `get_magic_quotes_*`, `session_register*`, `mhash*`, `mcrypt*`
  - PHP 8.4 対応 `PEAR::DB`（`DB::__callStatic` により `class LegacyDB extends DB { function connect($dsn) ... }` 型のサブクラスも無改造動作）
  - `scan_php52_compat.php`: クォートなし配列キー (`$arr[key]`)、呼び出し時参照渡し (`foo(&$a)`)、波括弧オフセット (`$s{0}` / `$_SERVER{PHP_SELF}`)、PHP 4 コンストラクタ、`=& count()`、0 引数 `mktime()`、クォートなし `define()` の検出・安全な自動修正（`--include-html` 対応）

### クイックスタート（AlmaLinux 10）

```bash
# 1. AlmaLinux 10 標準 AppStream の PHP 8.4 を導入
dnf install -y php8.4-cli php8.4-fpm php8.4-devel php8.4-mbstring php8.4-gd php8.4-xml

# 2. ビルド済み RPM を導入
dnf install -y rpm.almalinux10-php84-appstream.x86_64/php8.4-mysql40-1.0.1-1.el10.x86_64.rpm \
               rpm.almalinux10-php84-appstream.x86_64/php8.4-php52-compat-1.0.1-1.el10.noarch.rpm

# 3. 既存 PHP 5.2 コードの事前チェック（必要に応じて --fix --fix-unquoted-keys --include-html）
scan_php52_compat.php --check /var/www/html

# 4. 将来の dnf upgrade 後の再ビルド＆疎通検証
dnf upgrade -y "php8.4-*"
/usr/local/sbin/rebuild_mysql40.sh --restart
```

> **SJIS ソースのアプリを PHP 8.4 で動かす場合の注意**  
> `/etc/php.d/99-php52-compat.ini` で `zend.multibyte = On` と `zend.script_encoding = SJIS` を有効にする際は、必ず **`internal_encoding = SJIS`** も併せて設定してください（未指定だと PHP 8.4 がリテラルを UTF-8 に変換し、MySQL 4.0 側の SJIS 文字列と混在して文字化けします）。

---

## 2. PHP 5.2.17-SecPatched + MySQL 4.0.30-Y2106-local（無改造延命向け）

詳細は [`secpatched/README.md`](secpatched/README.md) および [`patches/CHANGELOG.md`](patches/CHANGELOG.md) を参照してください。

### 対応ディストリビューション

| ディレクトリ | 対象 OS | アーキテクチャ | PHP パッケージ形式 | OpenSSL / 期限切れ証明書対応 |
| :--- | :--- | :--- | :--- | :--- |
| [`secpatched/almalinux10/`](secpatched/almalinux10/) | AlmaLinux 10 (`x86_64_v2`) | `x86_64` | `local-php` + `local-pear` | System OpenSSL 3.5.x + 隔離版 `opt-openssl-allow-expired`（`/opt/openssl-allow-expired/`） |
| [`secpatched/almalinux10-httpd22/`](secpatched/almalinux10-httpd22/) | AlmaLinux 10 (`x86_64_v2`) + **Apache 2.2.34-SecPatched** | `x86_64` | `opt-httpd22` + `local-php-httpd22` (non-ZTS) | System OpenSSL 3.5.x + 隔離版 `opt-openssl-allow-expired`（`Order allow,deny` / `SSLRequire` そのまま維持） |
| [`secpatched/almalinux9/`](secpatched/almalinux9/) | AlmaLinux 9 (EOL 2032-05) | `x86_64` | `local-php` + `local-pear` | System OpenSSL 3.5.x + 隔離版 `opt-openssl-allow-expired`（`/opt/openssl-allow-expired/`） |
| [`secpatched/almalinux8/`](secpatched/almalinux8/) | AlmaLinux 8 (EOL 2029-05) | `x86_64` | `local-php` + `local-pear` | System OpenSSL 1.1.1k + 隔離版 `opt-openssl-allow-expired`（`/opt/openssl-allow-expired/`） |
| [`secpatched/al2023/`](secpatched/al2023/) | Amazon Linux 2023 | `x86_64` / `aarch64` | `local-php` + `local-pear` | System OpenSSL 3.5.8 + 隔離版 `opt-openssl-allow-expired`（`/opt/openssl-allow-expired/`） |
| [`secpatched/al2027/`](secpatched/al2027/) | Amazon Linux 2027 (Preview) | `aarch64` / `x86_64` | `local-php` + `local-pear` | System OpenSSL 3.5.8 + 隔離版 `opt-openssl-allow-expired`（公式 `mod_ssl-ossl.so` 切替） |
| [`secpatched/alpine/`](secpatched/alpine/) | Alpine Linux 3.25 (musl) | `x86_64` / `aarch64` | `local-php` + `local-pear` (`.apk`) | System OpenSSL 3.5.x + 隔離版 `opt-openssl-allow-expired`（`/opt/openssl-allow-expired/`） |
| [`secpatched/alpine-httpd22/`](secpatched/alpine-httpd22/) | Alpine Linux 3.25 (musl) + **Apache 2.2.34-SecPatched** | `x86_64` | `opt-httpd22` + `local-php-httpd22` (`.apk`) | System OpenSSL 3.5.x + 隔離版 `opt-openssl-allow-expired`（`Order allow,deny` / `SSLRequire` 維持） |
| [`secpatched/centos6/`](secpatched/centos6/) | CentOS 6.10 (`Vault` + `EPEL 6`) | `x86_64` | `local-php` + `local-pear` | System OpenSSL 1.0.1e（必要時は [`files.centos6/allow_expired_certificates/openssl-1.0.1e-58/`](files.centos6/allow_expired_certificates/openssl-1.0.1e-58/) 併用） |
| [`secpatched/centos6-httpd22/`](secpatched/centos6-httpd22/) | CentOS 6.10 + **Apache 2.2.34-SecPatched** | `x86_64` | `opt-httpd22` + `local-php-httpd22` (non-ZTS) | System OpenSSL 1.0.1e（OS `httpd 2.2.15` と非衝突、`files.centos6/` 併用可） |
| [`secpatched/centos5.i386/`](secpatched/centos5.i386/) | CentOS 5.11 (`Vault` + `EPEL 5`) | `i386` / `i686` | `local-php` + `local-pear` | System OpenSSL 0.9.8e（必要時は [`files.centos5/allow_expired_certificates/openssl-0.9.8e-40/`](files.centos5/allow_expired_certificates/openssl-0.9.8e-40/) 併用） |
| [`secpatched/centos5.i386-httpd22/`](secpatched/centos5.i386-httpd22/) | CentOS 5.11 + **Apache 2.2.34-SecPatched** | `i386` (QEMU) | `opt-httpd22` + `local-php-httpd22` (non-ZTS) | System OpenSSL 0.9.8e（隔離 APR 1.5 + 静的 PCRE 8.45、OS `httpd 2.2.3` と非衝突、`files.centos5/` 併用可） |

### 主な技術対応（[`patches/`](patches/) にて流用可能）
- **PHP 5.2.17 セキュリティバックポート（`01`〜`12`）**:
  - `CVE-2011-4885` (`max_input_vars` HashDOS)、`CVE-2006-7243` (NUL バイトパス)、`CVE-2015-4024` (RFC1867 DoS)、`CVE-2011-1938` (`AF_UNIX` バッファ溢れ)、`CVE-2013-6420` (ASN.1 時刻解析)、`CVE-2014-3597` (`dns_get_record`)、`CVE-2011-1148` (`substr_replace` UAF)、`CVE-2026-109618/109619` (OOM bailout 後 UAF)、`CVE-2016-7478/9137` (`unserialize` UAF)、`CVE-2018-7584` (HTTP ストリームアンダーフロー)、`CVE-2019-9638/9639`/`2018-14883` (`ext/exif` OOB Read、従来通り標準では `exif` 無効)、`CVE-2019-6977` (`imagecolormatch` ヒープ溢れ)。
  - `php -v` バナーは `PHP 5.2.17-SecPatched (5.2.17+sec202612)`。
  - 全ディストリビューションで既存 `local-php-5.2.17-1` 構成と統一した **`local-php-5.2.17-2.sec202612`** 形式（`/etc/*` 非含有、`local-pear` 分離、`bin/php` のみ strip）。
- **Apache HTTP Server 2.2.34-SecPatched（EOL 後セキュリティバックポート `01`〜`12` + OpenSSL 3.x 互換）**:
  - Apache 2.2 設定（`Order allow,deny` / `SSLRequire` 等）を書き換えずに継続稼働させたい場合向けに、[`patches/httpd-2.2.34/`](patches/httpd-2.2.34/) および隔離パッケージ（[`secpatched/almalinux10-httpd22/`](secpatched/almalinux10-httpd22/)・[`secpatched/alpine-httpd22/`](secpatched/alpine-httpd22/)・[`secpatched/centos6-httpd22/`](secpatched/centos6-httpd22/)・[`secpatched/centos5.i386-httpd22/`](secpatched/centos5.i386-httpd22/)：`opt-httpd22` + non-ZTS `local-php-httpd22`）を提供。`CVE-2017-9798` (Optionsbleed)〜`CVE-2025-49812` の主要 12 パッチ（17 CVE）をバックポート済み。
- **MySQL 4.0.30 の 2038 年問題対策（2106 年対応）**:
  - `TIMESTAMP` の内部 4 バイト格納フォーマットを維持したまま符号なし 32bit（最大 `4294967295` = `2106-02-07 06:28:15 UTC`）まで拡張（`4.0.30-Y2106-local`）。
- **OpenSSL 3.x 互換・期限切れ証明書 / SHA-1 / TLS 1.0 対応**:
  - **AlmaLinux 8 / 9 / 10・Amazon Linux 2023 / 2027・Alpine Linux**: OS 標準 OpenSSL（1.1.1k / 3.5.x）を無改造のまま残しつつ、期限切れ証明書許可パッチ済み OpenSSL を **`/opt/openssl-allow-expired/`**（`opt-openssl-allow-expired` パッケージ、`ld.so.conf.d` / `ld-musl-*.path` 非登録）に隔離配置。OS 標準 Apache 2.4 (`mod_ssl` / AL2027 は公式同梱の `mod_ssl-ossl.so`) へ `LD_LIBRARY_PATH` と `OPENSSL_CONF` を渡すだけで、Apache・`mod_ssl` のソースビルドなしに `SSLVerifyClient require` を含む期限切れ SHA-1 / TLS 1.0 mTLS に対応（OS 本体の `sshd`/`dnf`/`apk` に影響なし）。
  - **CentOS 5 / CentOS 6**: `local-php` 自体は OS 標準 OpenSSL をそのまま使用し、期限切れ証明書許可が必要な場合は `files.centos5/`・`files.centos6/` のパッチ済み `openssl` RPM を併用。

### ビルド例（リポジトリルートから）

```bash
# PHP 8.4 + mysql40.so 互換キット
docker build -f php84-almalinux10/Dockerfile -t tukiyo3/mysql4.0php8.4-appstream:almalinux10 .

# PHP 5.2.17-SecPatched + MySQL 4.0.30-Y2106-local
docker build --platform linux/amd64 -f secpatched/almalinux10/Dockerfile -t tukiyo3/mysql4.0php5.2:almalinux10-openssl3-x86_64 .
docker build -f secpatched/almalinux10-httpd22/Dockerfile -t tukiyo3/mysql4.0php5.2:almalinux10-httpd22-x86_64 .
docker build --platform linux/amd64 -f secpatched/almalinux9/Dockerfile  -t tukiyo3/mysql4.0php5.2:almalinux9-openssl3-x86_64 .
docker build --platform linux/amd64 -f secpatched/almalinux8/Dockerfile  -t tukiyo3/mysql4.0php5.2:almalinux8-secpatched-x86_64 .
docker build --platform linux/amd64 -f secpatched/centos6/Dockerfile     -t tukiyo3/mysql4.0php5.2:centos6-secpatched .
docker build --platform linux/amd64 -f secpatched/centos6-httpd22/Dockerfile -t tukiyo3/mysql4.0php5.2:centos6-httpd22-x86_64 .
./secpatched/centos5.i386/bootstrap-base.sh && docker build -f secpatched/centos5.i386/Dockerfile -t tukiyo3/mysql4.0php5.2:centos5-i386-secpatched .
docker build -f secpatched/centos5.i386-httpd22/Dockerfile -t tukiyo3/mysql4.0php5.2:centos5-i386-httpd22 .
docker build --platform linux/amd64 -f secpatched/al2023/Dockerfile      -t tukiyo3/mysql4.0php5.2:al2023-x86_64 .
docker build --platform linux/arm64 -f secpatched/al2027/Dockerfile      -t tukiyo3/mysql4.0php5.2:al2027-arm64 .
docker build --platform linux/amd64 -f secpatched/al2027/Dockerfile      -t tukiyo3/mysql4.0php5.2:al2027-x86_64 .
docker build --platform linux/amd64 -f secpatched/alpine/Dockerfile      -t tukiyo3/mysql4.0php5.2:alpine3.25-x86_64 .
docker build --platform linux/amd64 -f secpatched/alpine-httpd22/Dockerfile -t tukiyo3/mysql4.0php5.2:alpine3.25-httpd22-x86_64 .
docker build --platform linux/arm64 -f secpatched/alpine/Dockerfile      -t tukiyo3/mysql4.0php5.2:alpine3.25-arm64 .
```
