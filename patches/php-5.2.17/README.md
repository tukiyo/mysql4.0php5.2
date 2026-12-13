# PHP 5.2.17-SecPatched (Security Patched) Patches

任意のディストリビューションで `php-5.2.17.tar.bz2` をビルドする際に使用するパッチ群です。

## パッチ構成と適用順

### 1. `base/` — ビルド必須の基本パッチ（`patch -p0`）
| ファイル | 内容 |
| :--- | :--- |
| `php-5.2.17.patch` | libxml2 2.9+ API 互換パッチ |
| `gmp.patch` | 新しい GMP ヘッダとの互換パッチ |
| `php_functions.patch` | Apache 2.4 (`unixd_config`) 互換パッチ |

### 2. `openssl/` — OpenSSL バージョン別パッチ（`patch -p1`）
使用する OpenSSL に応じて **いずれか 1 系統** を選択します。

| ファイル | 対象 OpenSSL | 内容 |
| :--- | :--- | :--- |
| `php-5.2.17-openssl111.patch` | OpenSSL 1.1.1 | OpenSSL 1.1.1 Opaque API 対応 |
| `php-5.2.17-openssl3.patch` | OpenSSL 3.x | OpenSSL 3.x 対応、`/etc/php52-openssl3.cnf` 読み込み（`legacy` プロバイダ + SHA-1）、`tls://` TLS 1.0 固定 + `ssl://` TLS 1.0–1.3、`SECLEVEL=0` |
| `php-5.2.17-openssl3-allow-expired-certificates.patch` | OpenSSL 3.x（任意） | `php-5.2.17-openssl3.patch` 適用後に重ねて適用。PHP 側検証で期限切れ・有効開始前証明書を許可 |

### 3. `security/` — SecPatched セキュリティバックポート & バージョン識別（`patch -p1 --fuzz=0`）
OpenSSL 1.0.2 / 1.1.1 / 3.x いずれの構成でも適用できます。

| 順序 | ファイル | CVE / 項目 | 対象ファイル | 概要 |
| :--- | :--- | :--- | :--- | :--- |
| 01 | `01-php-5.2.17-cve-2011-4885-max-input-vars.patch` | CVE-2011-4885 | `main/php_globals.h`, `main/main.c`, `main/php_variables.c`, `main/rfc1867.c` | `max_input_vars` INI（既定 1000）をバックポートし HashDOS を防御 |
| 02 | `02-php-5.2.17-cve-2006-7243-null-byte-paths.patch` | CVE-2006-7243 | `ext/standard/filestat.c`, `ext/standard/file.c`, `Zend/zend_vm_execute.h` | ファイル関数および `include`/`require` パス中の NUL バイトを拒否 |
| 03 | `03-php-5.2.17-cve-2015-4024-rfc1867-dos.patch` | CVE-2015-4024 | `main/rfc1867.c` | multipart ヘッダ折り返しの $O(N^2)$ DoS 解消と行数/長さ上限追加 |
| 04 | `04-php-5.2.17-cve-2011-1938-socket-connect-af-unix.patch` | CVE-2011-1938 | `ext/sockets/sockets.c` | `socket_connect()` / `socket_bind()` の `AF_UNIX` `sun_path` 境界チェック |
| 05 | `05-php-5.2.17-cve-2013-6420-openssl-x509-asn1-time.patch` | CVE-2013-6420 | `ext/openssl/openssl.c` | `openssl_x509_parse()` の ASN.1 日時検証厳格化 |
| 06 | `06-php-5.2.17-cve-2014-3597-dns-get-record-overflow.patch` | CVE-2014-3597 | `ext/standard/dns.c` | `dns_get_record()` パケット終端・TXT 長境界チェック |
| 07 | `07-php-5.2.17-cve-2011-1148-substr-replace-uaf.patch` | CVE-2011-1148 | `ext/standard/string.c` | `substr_replace()` の zval 分離による Use-After-Free 修正 |
| 08 | `08-php-5.2.17-cve-2026-109618-oom-bailout-uaf.patch` | CVE-2026-109618 / CVE-2026-109619 | `main/main.c`, `Zend/zend_execute_API.c`, `Zend/zend_alloc.c`, `Zend/zend.c` | OOM `zend_bailout()` 後のシャットダウン UAF・永続ワーカー状態汚染・再帰 OOM 対策 |
| 09 | `09-php-5.2.17-cve-2016-7478-unserialize-uaf.patch` | CVE-2016-7478 / CVE-2016-9137 | `ext/standard/var_unserializer.re`, `ext/standard/var_unserializer.c` | `unserialize()` の上書き要素再参照拒否、`r:`/`R:` UAF・`is_ref` 破壊修正、`__wakeup()` 順序安全化 |
| 10 | `10-php-5.2.17-cve-2018-7584-http-stream-underflow.patch` | CVE-2018-7584 | `ext/standard/http_fopen_wrapper.c` | HTTP ステータス行／ヘッダ行解析時のバッファアンダーフロー修正と NUL 終端厳格化 |
| 11 | `11-php-5.2.17-cve-2019-9638-exif-oob-read.patch` | CVE-2019-9638 / CVE-2019-9639 / CVE-2018-14883 | `ext/exif/exif.c` | JPEG/TIFF/MakerNote 解析の整数オーバーフロー・境界外読み取り防止 |
| 12 | `12-php-5.2.17-cve-2019-6977-gd-colormatch-overflow.patch` | CVE-2019-6977 | `ext/gd/libgd/gd_topal.c`, `ext/gd/gd.c` | `gdImageColorMatch()` のパレット色インデックス範囲外書き込み（ヒープ BOF）防止 |
| 99 | `99-php-5.2.17-secpatched-version.patch` | バージョン表記 | `configure`, `configure.in`, `main/php_version.h`, `sapi/cli/php_cli.c` | `PHP_VERSION` を `5.2.17-SecPatched`、`php -v` バナーを `PHP 5.2.17-SecPatched (5.2.17+sec202612)` に設定 |

## 自動適用スクリプト（`apply.sh`）の使い方

```bash
# OpenSSL 3.x + 期限切れ証明書許可（PHP 側）+ セキュリティパッチ + SecPatched 表記
./apply.sh --src /path/to/php-5.2.17 --openssl 3 --allow-expired

# OpenSSL 1.1.1 + セキュリティパッチ + SecPatched 表記
./apply.sh --src /path/to/php-5.2.17 --openssl 1.1.1

# OpenSSL 1.0.2 (OpenSSL パッチ不要) + セキュリティパッチのみ（バージョン表記は 5.2.17 のまま）
./apply.sh --src /path/to/php-5.2.17 --openssl none --no-version

# 事前テスト（ソースを変更しない）
./apply.sh --src /path/to/php-5.2.17 --openssl 3 --allow-expired --dry-run
```
