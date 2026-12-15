# Apache HTTP Server 2.2.34-SecPatched Patches

Apache HTTP Server **2.2.34**（2.2 系最終版、2017 年 7 月リリース / 2017 年 12 月 EOL）を最新ディストリビューション（AlmaLinux 10 / 9 / 8 等、OpenSSL 3.5.x / 1.1.1k、APR 1.7、GCC 11〜14）上で安定稼働させ、かつ **EOL 後（2017〜2026）に Apache 2.4 系で修正された 2.2 系該当の主要脆弱性をバックポート**するためのポータブルパッチ集です。

> **2.2 系に構造上存在しない脆弱性について**  
> Apache 2.2 には `mod_http2`・`mod_md`・`mod_lua`・`mod_sed`・`mod_proxy_uwsgi`・`mod_session`・TLS 1.3 が存在しないため、2.4 系で多数発生した HTTP/2 RCE/DoS（`CVE-2026-137827`・`CVE-2025-53020`・`CVE-2024-27316` 等）や `mod_md`（`CVE-2025-55753`）・TLS 1.3 セッション再開バイパス（`CVE-2025-23048`）は構造上該当しません。本パッチ集は **2.2.34 のコードベースに実在する脆弱性** をすべて実ソース照合のうえバックポートしています。

## パッチ構成と適用順

### 1. `openssl/` — OpenSSL 1.1.1 / 3.x 互換パッチ（`patch -p1 --fuzz=0`）

| ファイル | 対象 OpenSSL | 内容 |
| :--- | :--- | :--- |
| `httpd-2.2.34-openssl111-3.patch` | OpenSSL 1.1.1k / 3.5.x（1.0.x とも `#if` 互換） | `modules/ssl/*` の不透明構造体 API 移行（`BIO_meth_new`・`X509_STORE_CTX_new`・`X509_OBJECT_new`・`X509_NAME_entry_count`・`DH_set0_pqg`・`SSL_CTX_clear_extra_chain_certs` 等）、`TLS_server_method()` + `SSL_CTX_set_{min,max}_proto_version()` 切替、OpenSSL 3.x の `DEFAULT`/`PROFILE=SYSTEM` 互換のための `:!aNULL:!eNULL:!EXP` 末尾付与化、Apache 2.2 `SSLRequire` / 再ネゴシエーション安定稼働のための TLS 1.2 上限設定（`SSL_OP_NO_TLSv1_3`）、`support/ab.c` および `configure` の OpenSSL 3.x 対応 |

### 2. `security/` — EOL 後セキュリティバックポート & バージョン識別（`patch -p1 --fuzz=0`）

| 順序 | ファイル | CVE / 項目 | 対象ファイル | 概要 |
| :--- | :--- | :--- | :--- | :--- |
| 01 | `01-httpd-2.2.34-cve-2017-9798-optionsbleed.patch` | CVE-2017-9798 (Optionsbleed) | `server/core.c` | `.htaccess` 内 `<Limit>` での未登録 HTTP メソッド登録を拒否し、解放済みメモリ漏洩を防止 |
| 02 | `02-httpd-2.2.34-cve-2017-15715-filesmatch-newline.patch` | CVE-2017-15715 | `server/util_pcre.c` | 単一行正規表現へ `PCRE_DOLLAR_ENDONLY` を付与し、`evil.php\n` による `<FilesMatch "\.php$">` 回避を防止 |
| 03 | `03-httpd-2.2.34-cve-2017-15710-authnz-ldap-oob.patch` | CVE-2017-15710 | `modules/aaa/mod_authnz_ldap.c` | 短い `Accept-Language` ヘッダ時の `language[2] = '\0'` 境界外書き込みを防止 |
| 04 | `04-httpd-2.2.34-cve-2018-1312-auth-digest-nonce.patch` | CVE-2018-1312 | `modules/aaa/mod_auth_digest.c` | `gen_nonce_hash()` で起動時初期化済みの乱数 `secret` を動的ハッシュするよう修正（ゼロ埋めシークレット不具合解消） |
| 05 | `05-httpd-2.2.34-cve-2019-0220-merge-slashes.patch` | CVE-2019-0220 | `server/request.c` | `ap_location_walk` / `translate_name` / `mod_rewrite` 前に連続スラッシュ（`///`）を `ap_no2slash()` で正規化 |
| 06 | `06-httpd-2.2.34-cve-2019-10092-proxy-error-xss.patch` | CVE-2019-10092 | `modules/proxy/proxy_util.c` | `ap_proxyerror()` の HTML エラーページから `<a href>` URI 反射を削除し限定 XSS / フィッシングを防止 |
| 07 | `07-httpd-2.2.34-cve-2021-39275-escape-quotes-overflow.patch` | CVE-2021-39275 | `server/util.c` | `ap_escape_quotes()` の `else if` 欠落によるヒープバッファオーバーフロー修正および `apr_size_t` 化 |
| 08 | `08-httpd-2.2.34-cve-2022-22720-request-smuggling.patch` | CVE-2022-22720 | `modules/http/http_filters.c` | `ap_discard_request_body()` 失敗時に必ず `r->connection->keepalive = AP_CONN_CLOSE` を設定し HTTP Request Smuggling を防止 |
| 09 | `09-httpd-2.2.34-cve-2022-31813-proxy-xff-strip.patch` | CVE-2022-31813 | `modules/proxy/mod_proxy_http.c` | クライアント由来 `Connection:` hop-by-hop ヘッダ削除後に `X-Forwarded-For` / `X-Forwarded-Host` / `X-Forwarded-Server` を付与し、IP・ホスト偽装／削除を防止 |
| 10 | `10-httpd-2.2.34-cve-2023-25690-proxy-crlf-smuggling.patch` | CVE-2023-25690 / CVE-2020-1927 / CVE-2019-10098 | `modules/proxy/mod_proxy_http.c`, `modules/mappers/mod_rewrite.c` | プロキシ転送先 URL・メソッドおよび `mod_rewrite` リダイレクト先 `Location:` 内の CR/LF・制御文字・プロトコル相対 `//` を厳格拒否し Request Smuggling / Open Redirect を防止 |
| 11 | `11-httpd-2.2.34-cve-2024-38474-38475-38476-rewrite-proxy.patch` | CVE-2024-38474 / CVE-2024-38475 / CVE-2024-38476 / CVE-2024-39573 | `modules/mappers/mod_rewrite.c`, `modules/proxy/mod_proxy_http.c`, `server/config.c` | 後方参照由来の `?` クエリ分割（`%3f` 回避）・未信頼 `prefix_stat` による DocumentRoot 外ファイル漏洩・未信頼 `proxy:` 注入 SSRF・バックエンド応答 `Content-Type` による内部ハンドラ起動をすべて遮断 |
| 12 | `12-httpd-2.2.34-cve-2025-49812-ssl-disable-optional.patch` | CVE-2025-49812 | `modules/ssl/ssl_engine_config.c` | MitM セッションハイジャックの温床となる `SSLEngine Optional`（RFC 2817 TLS アップグレード）を無効化 |
| 99 | `99-httpd-2.2.34-secpatched-version.patch` | バージョン識別 | `include/ap_release.h` | `AP_SERVER_ADD_STRING` を `"-SecPatched"` に設定（`httpd -v` で `Apache/2.2.34-SecPatched (Unix)` と表示） |

## 自動適用スクリプト（`apply.sh`）の使い方

```bash
tar xjf httpd-2.2.34.tar.bz2
/path/to/patches/httpd-2.2.34/apply.sh --src ./httpd-2.2.34

# 事前テスト（ソースを変更しない）
/path/to/patches/httpd-2.2.34/apply.sh --src ./httpd-2.2.34 --dry-run
```
