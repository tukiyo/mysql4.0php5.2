# OpenSSL Patches & Configuration

OpenSSL のバージョンによって、期限切れ証明書許可およびレガシープロトコル（TLS 1.0 / SHA-1 / RC4 等）対応の適用先が異なります。

## 収録ファイル

| ファイル | 対象 OpenSSL | 役割 |
| :--- | :--- | :--- |
| `openssl-1.1.1k-allow-expired-certificates.patch` | OpenSSL 1.1.1k（ソースビルド / SRPM 再ビルド） | `crypto/x509/x509_vfy.c` の `check_cert_time()` 冒頭で `return 1;` し、有効期限切れ・有効開始前の証明書をエラーにしないパッチ（`-p1`）。Oracle Linux 8 (`openssl-1.1.1k`)・AlmaLinux 9 (`compat-openssl11-1.1.1k`) で実証済。 |
| `php52-openssl3.cnf` | OpenSSL 3.x（システム標準ライブラリ無改変） | PHP 5.2 起動時に `/etc/php52-openssl3.cnf` として読み込み、`default` + `legacy` プロバイダ（RC4 / RC2 / MD4）、RHEL/AlmaLinux/Amazon Linux 系向け `rh-allow-sha1-signatures = yes`、および独立セクション `[php52_compat]` による期限切れ証明書許可オプション（`allow_expired_certs = no` デフォルト）を提供する設定ファイル。 |

## 期限切れ証明書許可オプション（`[php52_compat]`）

OpenSSL 3.x 構成では、期限切れ証明書許可は **デフォルト無効（`no`）** であり、`/etc/php52-openssl3.cnf`（または `$OPENSSL_CONF` / 標準 `openssl.cnf`）の独立セクションで切り替えます。

```ini
[php52_compat]
allow_expired_certs = yes   # yes/on/true/1 で有効（未指定・その他は no）
```

- **公式 OpenSSL パッケージとの共存安全性**: `[php52_compat]` は `[openssl_init]` から参照されない独立セクションのため、OS 公式の OpenSSL（`openssl` CLI / `libssl` / `httpd` 等）がこの設定ファイルを読み込んでも完全に無視され、起動不能になりません。
- **`phpinfo()` 非露出**: `php.ini` ディレクティブではなく OpenSSL 設定から直接読み込むため、`phpinfo()` / `php -i` には出力されません。
- **Apache 起動時ログ出力**: Apache（`mod_php5`）起動時に、現在の有効/無効状態と参照元が Apache のエラーログに出力されます：
  ```text
  [alt-php52/openssl] allow_expired_certs=DISABLED (source: /etc/php52-openssl3.cnf)
  ```
  設定変更後は `httpd` の再起動（またはリロード）で反映されます。

## Apache 2.4 (`mod_ssl`) で SHA-1・有効期限切れ CA／証明書を使う設定

クライアント側が有効期限をチェックしない前提で、Apache 2.4 (`mod_ssl`) が SHA-1 署名・RSA 1024/2048bit・有効期限切れの CA／サーバ証明書を配信する場合、Apache や OpenSSL 本体の改造は不要で、設定のみで対応できます（サンプル: `etc/systemd/system/httpd.service.d/10-php52-openssl3.conf`, `etc/httpd/conf.d/ssl-legacy-sha1.conf.example`）。

- **AlmaLinux 10 / Amazon Linux 2023（OpenSSL 3.x 版 `mod_ssl`）**:
  1. systemd drop-in `/etc/systemd/system/httpd.service.d/10-php52-openssl3.conf` で `httpd` に `Environment="OPENSSL_CONF=/etc/php52-openssl3.cnf"` を渡す（`rh-allow-sha1-signatures = yes` を `httpd` のみへ適用）。
  2. `<VirtualHost *:443>` に `SSLProtocol all` と `SSLCipherSuite DEFAULT:@SECLEVEL=0` を指定する（既定の `PROFILE=SYSTEM` だと RSA 1024bit で `ee key too small` 起動失敗、および TLS 1.0/1.1 が拒否される）。
- **Amazon Linux 2027（AWS-LC 版 `mod_ssl`）**:
  - `mod_ssl` が AWS-LC にリンクされているため、`SSLCipherSuite` に `@SECLEVEL=0` を書くと `INVALID_COMMAND` で起動失敗します。代わりに `SSLProtocol all` と `SSLCipherSuite DEFAULT`（または `ALL:!aNULL:!eNULL`）を指定してください。
- ※もし Apache 側がクライアント証明書を検証する `SSLVerifyClient require` で期限切れ CA を許容したい場合は、`mod_ssl` 側で時刻検証が走るため上記設定だけでは拒否されます（サーバ証明書配信＋クライアント側非検証の用途では上記で動作します）。

## バージョン別の適用方法

### 1. OpenSSL 3.x 環境（AlmaLinux 10 / RHEL 10 / Ubuntu 22.04–26.04 等）
OS 標準の `libssl.so.3` / `libcrypto.so.3` には **パッチを当てません**。代わりに以下の 2 点を適用します。

1. PHP 側に `patches/php-5.2.17/openssl/php-5.2.17-openssl3.patch`（および必要に応じ `php-5.2.17-openssl3-allow-expired-certificates.patch`）を適用する。
2. 本ディレクトリの `php52-openssl3.cnf` を `/etc/php52-openssl3.cnf` に配置する。
   ```bash
   install -m 0644 php52-openssl3.cnf /etc/php52-openssl3.cnf
   ```
   > **Debian / Ubuntu 系へ流用する際の補足**: `rh-allow-sha1-signatures = yes` は RHEL / AlmaLinux / Rocky 系の OpenSSL 3 独自ディレクティブです。Debian / Ubuntu の OpenSSL 3 では `CipherString = DEFAULT:@SECLEVEL=0` により SHA-1 と TLS 1.0 が許可されます（もし OpenSSL 起動時に未知ディレクティブでエラーになる環境があれば `rh-allow-sha1-signatures` の 1 行を削除してください）。

### 2. OpenSSL 1.1.1k 環境（Oracle Linux 8 / AlmaLinux 9 / Ubuntu 20.04 等）
OpenSSL 1.1.1k をソース（または SRPM）からビルドする際に `openssl-1.1.1k-allow-expired-certificates.patch` を `-p1` で適用します。

```bash
cd openssl-1.1.1k
patch -p1 < /path/to/patches/openssl/openssl-1.1.1k-allow-expired-certificates.patch
```

※ RPM spec ファイル（例: `openssl.spec` / `compat-openssl11.spec`）へ組み込む場合は `SOURCES/` へコピーして `Patch900:` として登録します（参考: `Dockerfile/ol8`, `Dockerfile/almalinux9`）。

### 3. （参考）OpenSSL 1.0.2u 環境（CentOS 6 / 7 等）
OpenSSL 1.0.2u をソースビルドしていた旧環境では、`crypto/x509/x509_vfy.c` の `check_cert_time()` 相当箇所へ `return 1;` を挿入する手法（`Dockerfile/centos6-openssl102u` 参照）が使われていました。新規環境では OpenSSL 3.x または 1.1.1k 方式を推奨します。
