# Changelog — PHP 5.2.17-SecPatched & `mysql4.0.30-Y2106-local`

## PHP 5.2.17-SecPatched (`alt-php52-5.2.17-SecPatched.local.ossl3.el10`)

### Version & Package Identification
- **Package Rename (`alt-php52`)**: Renamed PHP RPM from `local-php` to `alt-php52` (with `Provides`/`Obsoletes: local-php` for seamless upgrades) and bundled docs under `/usr/share/doc/alt-php52/`.
- **Security Patched Branding (`SecPatched`)** (`patches/php-5.2.17/security/99-php-5.2.17-secpatched-version.patch`): Set `PHP_EXTRA_VERSION="-SecPatched"` so `PHP_VERSION`, `phpversion()`, and Apache SAPI identify as `PHP 5.2.17-SecPatched`, and display `PHP 5.2.17-SecPatched (5.2.17+sec202612)` in `php -v` (no date stamp in RPM Release).

### Security Backports (`patches/php-5.2.17/security/01..12`)
- **CVE-2011-4885** (`01-php-5.2.17-cve-2011-4885-max-input-vars.patch`): Backported `max_input_vars` INI directive (default `1000`) to protect GET, POST, COOKIE, and multipart/form-data parsers against HashDOS CPU exhaustion.
- **CVE-2006-7243** (`02-php-5.2.17-cve-2006-7243-null-byte-paths.patch`): Rejected NUL (`\0`) byte path truncation in `stat`/`file_exists`/`is_*`, `fopen`, `file_get_contents`, `file_put_contents`, `file`, `readfile`, `rename`, `unlink`, `copy`, and `include`/`require`.
- **CVE-2015-4024** (`03-php-5.2.17-cve-2015-4024-rfc1867-dos.patch`): Fixed quadratic $O(N^2)$ memory/CPU DoS in `multipart_buffer_headers()` and added header line count / folded header length limits.
- **CVE-2011-1938** (`04-php-5.2.17-cve-2011-1938-socket-connect-af-unix.patch`): Added `sizeof(sun_path)` bounds validation to `socket_connect()` and `socket_bind()` for `AF_UNIX` sockets to prevent stack buffer overflow.
- **CVE-2013-6420** (`05-php-5.2.17-cve-2013-6420-openssl-x509-asn1-time.patch`): Hardened `asn1_time_to_time_t()` in `ext/openssl/openssl.c` with strict ASN.1 type, exact length, NUL-byte, and digit validation.
- **CVE-2014-3597** (`06-php-5.2.17-cve-2014-3597-dns-get-record-overflow.patch`): Added packet end-pointer bounds checks (`CHECKCP`) and TXT sub-string length validation to `php_parserr()` in `ext/standard/dns.c`.
- **CVE-2011-1148** (`07-php-5.2.17-cve-2011-1148-substr-replace-uaf.patch`): Separated zvals unconditionally prior to in-place conversion in `substr_replace()` to eliminate use-after-free.
- **CVE-2026-109618 / CVE-2026-109619** (`08-php-5.2.17-cve-2026-109618-oom-bailout-uaf.patch`): Hardened OOM `zend_bailout()` and `php_request_shutdown()` by clearing `EG(opline_ptr)`, `EG(active_op_array)`, `EG(current_execute_data)`, `PG(http_globals)`, `OG` output buffers, `BG(user_shutdown_function_names)`, error/exception handlers, and `EG(in_autoload)`, and terminating safely with `_exit(1)` on recursive shutdown OOM.
- **CVE-2016-7478 / CVE-2016-9137** (`09-php-5.2.17-cve-2016-7478-unserialize-uaf.patch`): Fixed `unserialize()` UAF and type confusion in `var_unserializer.re`/`.c` by registering overwritten zvals with `var_push_dtor()`, invalidating replaced `var_hash` slots so `r:`/`R:` fail cleanly (`return 0`), fixing `r:` `var_replace()`/`is_ref` handling, and validating `finish_nested_data()` before invoking `__wakeup()`.
- **CVE-2018-7584** (`10-php-5.2.17-cve-2018-7584-http-stream-underflow.patch`): Prevented stack/heap buffer underflow in `ext/standard/http_fopen_wrapper.c` when stripping CR/LF from empty or single-LF HTTP status/header lines and enforced strict length/NUL bounds.
- **CVE-2019-9638 / CVE-2019-9639 / CVE-2018-14883** (`11-php-5.2.17-cve-2019-9638-exif-oob-read.patch`): Added overflow-safe component/offset/length bounds checks across `ext/exif/exif.c` (`exif_process_IFD_in_MAKERNOTE`, `exif_process_IFD_TAG`, `exif_process_IFD_in_JPEG`, `exif_process_IFD_in_TIFF`, `exif_iif_add_value`) and enabled shared `exif.so`.
- **CVE-2019-6977** (`12-php-5.2.17-cve-2019-6977-gd-colormatch-overflow.patch`): Added palette index bounds checking (`0 <= color < im2->colorsTotal <= gdMaxColors`) in `gdImageColorMatch()` (`ext/gd/libgd/gd_topal.c`) and error handling in `ext/gd/gd.c`.

### MySQL 4.0.30 Y2106 Extension (`opt-mysql4-4.0.30-Y2106.local.el10` / `mysql4.0.30-Y2106-local`)
- **Server Version Branding**: Built with `--with-server-suffix=-Y2106-local` so `mysqld --version` and `SELECT VERSION()` report `4.0.30-Y2106-local`.
- **Y2106 Unsigned 32-bit `TIMESTAMP`** (`patches/mysql-4.0.30/mysql-4.0.30-y2106-uint32-timestamp.patch`): Extended `TIMESTAMP_MAX_YEAR` (`2106`) and `TIMESTAMP_MAX_VALUE` (`4294967295UL` = `2106-02-07 06:28:15 UTC`), fixed signed `longget()` sign-extension in `Field_timestamp::get_timestamp()` and `Field_timestamp::get_date()`, and fixed 4-digit year formatting for years `2070–2106` in `val_int()` / `val_str()`. Preserves the existing 4-byte `HA_KEYTYPE_ULONG_INT` on-disk and index format.

### OpenSSL 3.x / 1.1.1 Compatibility
- Added `patches/php-5.2.17/openssl/php-5.2.17-openssl3.patch` (OpenSSL 3.x API, `default` + `legacy` providers via `/etc/php52-openssl3.cnf`, `rh-allow-sha1-signatures = yes`, `SECLEVEL=0`, `OPENSSL_ALGO_SHA256/384/512`, `tls://` TLS 1.0 fixed, `ssl://` TLS 1.0–1.3).
- Added standalone `patches/php-5.2.17/openssl/php-5.2.17-openssl3-allow-expired-certificates.patch` for configurable PHP-side expired certificate acceptance without modifying system `openssl-libs`:
  - Controlled via independent `[php52_compat]` section (`allow_expired_certs = no|yes`, default `no` / strict) in `$OPENSSL_CONF`, `/etc/php52-openssl3.cnf`, or system `openssl.cnf`.
  - Safely ignored by official OS OpenSSL packages (`[php52_compat]` is unreferenced by `[openssl_init]`).
  - Not exposed in `php.ini` or `phpinfo()`; logs `[alt-php52/openssl] allow_expired_certs=ENABLED|DISABLED (source: ...)` to Apache error log at startup.
- Added `patches/openssl/openssl-1.1.1k-allow-expired-certificates.patch` and `patches/php-5.2.17/openssl/php-5.2.17-openssl111.patch` for OpenSSL 1.1.1k distributions.
