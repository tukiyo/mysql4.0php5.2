# Changelog — PHP 5.2.17-SecPatched (`5.2.17+sec202612`) & MySQL 4.0.30-Y2106-local

## PHP 5.2.17-SecPatched (`5.2.17+sec202612`)

### Version & Package Identification
- **Drop-in `local-php` Packaging (CentOS 5.11 `i386` / CentOS 6 `x86_64` / AlmaLinux 8・9・10 `x86_64` / Amazon Linux 2023 `x86_64` / Amazon Linux 2027 `aarch64`・`x86_64` / Alpine Linux 3.25 `x86_64`・`aarch64`)**:
  - Packaged as `local-php-5.2.17-2.sec202612` (`.i386` / `.el6.x86_64` / `.el8.x86_64` / `.el9.x86_64` / `.el10.x86_64` / `.amzn2023.x86_64` / `.amzn2027.{aarch64,x86_64}`, and `local-php-5.2.17-r2.apk` on Alpine Linux) so existing `local-php-5.2.17-1` installations can be upgraded directly via `rpm -Uvh`.
  - Excludes all `/etc/*` files (`/etc/php.ini`, `/etc/php.d/*`, `/etc/httpd/conf.d/*`, `/etc/apache2/conf.d/*`, etc.) so existing host or configuration-managed files are never overwritten on upgrade (EL8 / EL9 / EL10 / AL2023 / AL2027 / Alpine bundle sample configs under `/usr/share/doc/local-php/etc-samples/`).
  - Excludes PEAR CLI wrappers (`pear`, `peardev`, `pecl`, `php_beautifier`, `gen_php_doc.sh`) so `local-php` and `local-pear` (`Requires: local-php = 5.2.17`) coexist with zero file overlap.
  - Strips `/usr/local/php/bin/php` only (keeping `libphp5.so` and shared extensions unstripped) to match legacy build behavior; bundles documentation and applied patches under `/usr/share/doc/local-php/`.
- **Security Patched Branding (`SecPatched`)** (`patches/php-5.2.17/security/99-php-5.2.17-secpatched-version.patch`):
  - Sets `PHP_EXTRA_VERSION="-SecPatched"` so `PHP_VERSION`, `phpversion()`, and Apache SAPI identify as `PHP 5.2.17-SecPatched`, and displays `PHP 5.2.17-SecPatched (5.2.17+sec202612)` in `php -v`.

### Security Backports (`patches/php-5.2.17/security/01..12`)
- **CVE-2011-4885** (`01-php-5.2.17-cve-2011-4885-max-input-vars.patch`): Backported `max_input_vars` INI directive (default `1000`) to protect GET, POST, COOKIE, and multipart/form-data parsers against HashDOS CPU exhaustion.
- **CVE-2006-7243** (`02-php-5.2.17-cve-2006-7243-null-byte-paths.patch`): Rejected NUL (`\0`) byte path truncation in `stat`/`file_exists`/`is_*`, `fopen`, `file_get_contents`, `file_put_contents`, `file`, `readfile`, `rename`, `unlink`, `copy`, and `include`/`require`.
- **CVE-2015-4024** (`03-php-5.2.17-cve-2015-4024-rfc1867-dos.patch`): Fixed quadratic O(N^2) memory/CPU DoS in `multipart_buffer_headers()` and added header line count / folded header length limits.
- **CVE-2011-1938** (`04-php-5.2.17-cve-2011-1938-socket-connect-af-unix.patch`): Added `sizeof(sun_path)` bounds validation to `socket_connect()` and `socket_bind()` for `AF_UNIX` sockets to prevent stack buffer overflow.
- **CVE-2013-6420** (`05-php-5.2.17-cve-2013-6420-openssl-x509-asn1-time.patch`): Hardened `asn1_time_to_time_t()` in `ext/openssl/openssl.c` with strict ASN.1 type, exact length, NUL-byte, and digit validation.
- **CVE-2014-3597** (`06-php-5.2.17-cve-2014-3597-dns-get-record-overflow.patch`): Added packet end-pointer bounds checks (`CHECKCP`) and TXT sub-string length validation to `php_parserr()` in `ext/standard/dns.c`.
- **CVE-2011-1148** (`07-php-5.2.17-cve-2011-1148-substr-replace-uaf.patch`): Separated zvals unconditionally prior to in-place conversion in `substr_replace()` to eliminate use-after-free.
- **CVE-2026-109618 / CVE-2026-109619** (`08-php-5.2.17-cve-2026-109618-oom-bailout-uaf.patch`): Hardened OOM `zend_bailout()` and `php_request_shutdown()` by clearing `EG(opline_ptr)`, `EG(active_op_array)`, `EG(current_execute_data)`, `PG(http_globals)`, `OG` output buffers, `BG(user_shutdown_function_names)`, error/exception handlers, and `EG(in_autoload)`, and terminating safely with `_exit(1)` on recursive shutdown OOM.
- **CVE-2016-7478 / CVE-2016-9137** (`09-php-5.2.17-cve-2016-7478-unserialize-uaf.patch`): Fixed `unserialize()` UAF and type confusion in `var_unserializer.re`/`.c` by registering overwritten zvals with `var_push_dtor()`, invalidating replaced `var_hash` slots so `r:`/`R:` fail cleanly (`return 0`), fixing `r:` `var_replace()`/`is_ref` handling, and validating `finish_nested_data()` before invoking `__wakeup()`.
- **CVE-2018-7584** (`10-php-5.2.17-cve-2018-7584-http-stream-underflow.patch`): Prevented stack/heap buffer underflow in `ext/standard/http_fopen_wrapper.c` when stripping CR/LF from empty or single-LF HTTP status/header lines and enforced strict length/NUL bounds.
- **CVE-2019-9638 / CVE-2019-9639 / CVE-2018-14883** (`11-php-5.2.17-cve-2019-9638-exif-oob-read.patch`): Added overflow-safe component/offset/length bounds checks across `ext/exif/exif.c` (`exif_process_IFD_in_MAKERNOTE`, `exif_process_IFD_TAG`, `exif_process_IFD_in_JPEG`, `exif_process_IFD_in_TIFF`, `exif_iif_add_value`); `ext/exif` remains disabled by default in standard builds to match legacy builds and minimize attack surface.
- **CVE-2019-6977** (`12-php-5.2.17-cve-2019-6977-gd-colormatch-overflow.patch`): Added palette index bounds checking (`0 <= color < im2->colorsTotal <= gdMaxColors`) in `gdImageColorMatch()` (`ext/gd/libgd/gd_topal.c`) and error handling in `ext/gd/gd.c`.

### OpenSSL Compatibility & Expired Certificate Handling
- **AlmaLinux 9 / 10・Amazon Linux 2023 / 2027・Alpine Linux 3.25 (`local-php` + `opt-openssl-allow-expired` OpenSSL 3.5.x)**:
  - `local-php` applies `patches/php-5.2.17/openssl/php-5.2.17-openssl3.patch` for OpenSSL 3.x API compatibility only (no PHP-side expired-certificate patch).
  - Expired certificate acceptance (including Apache 2.4 `mod_ssl` `SSLVerifyClient require` with expired SHA-1 / TLS 1.0 CA, server, and client certificates) is provided by the separate isolated **`opt-openssl-allow-expired`** package installed under `/opt/openssl-allow-expired/` (`patches/openssl/openssl-3.5-allow-expired-certificates.patch` + `opt-openssl3-allow-expired.cnf`, or `opt-openssl3-generic-allow-expired.cnf` on Alpine Linux). It is NOT registered in `/etc/ld.so.conf.d/` or `/etc/ld-musl-*.path`, does not touch OS `openssl-libs` / `libssl3`, and is enabled selectively for `httpd` via `LD_LIBRARY_PATH` + `OPENSSL_CONF` (systemd drop-in or OpenRC / container env). On Amazon Linux 2027, switch `/etc/httpd/conf.modules.d/00-ssl.conf` to the official OpenSSL-linked `mod_ssl-ossl.so`.
- **AlmaLinux 8 (`local-php` + `opt-openssl-allow-expired` OpenSSL 1.1.1k)**:
  - `local-php` applies `patches/php-5.2.17/openssl/php-5.2.17-openssl111.patch` against stock OS OpenSSL 1.1.1k.
  - Expired certificate acceptance for Apache 2.4 `mod_ssl` is provided by isolated **`opt-openssl-allow-expired`** under `/opt/openssl-allow-expired/` (`patches/openssl/openssl-1.1.1k-allow-expired-certificates.patch` + `opt-openssl111-allow-expired.cnf`) via `httpd.service` systemd drop-in.
- **CentOS 5.11 `i386` / CentOS 6 `x86_64` (`local-php`)**:
  - Built cleanly against stock OS OpenSSL (`0.9.8e` / `1.0.1e`) with no custom PHP-side expired-certificate patch.
  - When expired-certificate acceptance is needed for `httpd + mod_ssl`, pair with the rebuilt OS `openssl` RPM under `files.centos5/allow_expired_certificates/openssl-0.9.8e-40/` or `files.centos6/allow_expired_certificates/openssl-1.0.1e-58/`.

## MySQL 4.0.30 Y2106 Extension (`opt-mysql4` / `mysql4.0.30-Y2106-local`)
- **Server Version Branding**: Built with `--with-server-suffix=-Y2106-local` so `mysqld --version` and `SELECT VERSION()` report `4.0.30-Y2106-local`.
- **Y2106 Unsigned 32-bit `TIMESTAMP`** (`patches/mysql-4.0.30/mysql-4.0.30-y2106-uint32-timestamp.patch`): Extended `TIMESTAMP_MAX_YEAR` (`2106`) and `TIMESTAMP_MAX_VALUE` (`4294967295UL` = `2106-02-07 06:28:15 UTC`), fixed signed `longget()` sign-extension in `Field_timestamp::get_timestamp()` and `Field_timestamp::get_date()`, and fixed 4-digit year formatting for years `2070–2106` in `val_int()` / `val_str()`. Preserves the existing 4-byte `HA_KEYTYPE_ULONG_INT` on-disk and index format.
