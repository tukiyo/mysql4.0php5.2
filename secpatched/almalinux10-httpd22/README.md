# AlmaLinux 10 + Apache HTTP Server 2.2.34-SecPatched (`opt-httpd22`)

新しいディストリビューション（**AlmaLinux 10 (`x86_64_v2`), EOL 2035-05-31**）上で、Apache HTTP Server **2.2 系（`2.2.34-SecPatched`）** と **`PHP 5.2.17-SecPatched`（non-ZTS）+ `MySQL 4.0.30-Y2106-local`** をそのまま継続稼働させるための隔離ビルド構成です。

既存の CentOS 5 / CentOS 6 の `httpd.conf`（`Order allow,deny` / `Allow from all` / `SSLRequire` / `NameVirtualHost` / `.htaccess`）を Apache 2.4 構文へ書き換えずに、最新 OS 上へ安全に載せ替える用途を想定しています。

## なぜ AlmaLinux 10 を選定したか

| 観点 | AlmaLinux 10 (`x86_64_v2`) を選んだ理由 |
| :--- | :--- |
| **最も新しい長期サポート OS** | RHEL 10 互換の最新エンタープライズ Linux（**2035 年 5 月までサポート**）。今後の OS 延命寿命が最長。 |
| **APR 1.7 + OpenSSL 3.5.x の安定性** | OS 保守の `apr` / `apr-util` / `openssl-libs` を利用しつつ、PCRE 8.45 だけを `/opt/httpd22` 内に静的リンク隔離することで OS 側 `pcre2` と完全無衝突。 |
| **既存 `secpatched/almalinux10/` 資産の再利用** | `opt-mysql4`・`opt-libmcrypt`・`local-pear`・`opt-openssl-allow-expired`（期限切れ・SHA-1・TLS 1.0 証明書許可）をそのまま共有可能。 |
| **将来移行のしやすさ** | 同一 OS 上で `opt-httpd22`（2.2）→ OS 標準 `httpd` 2.4 → AppStream `php8.4`（[`../../php84-almalinux10/`](../../php84-almalinux10/)）へ段階移行できる。 |

※ パッチ群（[`../../patches/httpd-2.2.34/`](../../patches/httpd-2.2.34/)）はディストリビューション非依存のため、AlmaLinux 9 / 8 等の別ディストリビューションにもそのまま流用可能です。

## パッケージ構成（`rpm.almalinux10-httpd22.x86_64/`）

| パッケージ / ファイル | インストール先・内容 |
| :--- | :--- |
| `opt-httpd22-2.2.34-1.sec202612.el10.x86_64.rpm` | `/opt/httpd22/` 一式（`prefork` MPM・`mod_ssl` OpenSSL 3.x 対応・EOL 後 CVE 12 件パッチ適用済み）+ `opt-httpd22.service` + `opt-openssl-allow-expired` 用 systemd drop-in サンプル。OS 標準 `httpd` 2.4 と衝突しない。 |
| `local-php-httpd22-5.2.17-2.sec202612.el10.x86_64.rpm` | `/usr/local/php/*` + `/opt/httpd22/modules/libphp5.so`（`prefork` ビルドのため CentOS 5/6 と同じ **non-ZTS** `no-debug-non-zts-20060613`）。`Provides: local-php = 5.2.17-2.sec202612.el10`、`Conflicts: local-php`、`/etc/*` 非含有（サンプル設定は `/usr/share/doc/local-php/etc-samples/`）。 |
| `xdebug52-httpd22.so` | 必要時のみ配置する開発・デバッグ用 Xdebug 拡張（RPM 外）。 |

### 併用する AlmaLinux 10 共通パッケージ（[`../almalinux10/`](../almalinux10/) の成果物 `rpm.almalinux10-openssl3.x86_64/` から流用）

- `local-pear-5.2.17-1.el10.noarch.rpm`（`Provides: local-php` により `local-php-httpd22` とそのまま共存）
- `opt-mysql4-4.0.30-Y2106.local.el10.x86_64.rpm`
- `opt-libmcrypt-2.5.8-1.el10.x86_64.rpm`
- `opt-openssl-allow-expired-3.5.10-1.sec202612.el10.x86_64.rpm`（期限切れ・SHA-1・TLS 1.0 のクライアント証明書／サーバ証明書を `opt-httpd22` のみで許可する場合）

## 適用済みセキュリティパッチ（2017〜2026 EOL 後バックポート）

詳細は [`../../patches/httpd-2.2.34/README.md`](../../patches/httpd-2.2.34/README.md) を参照してください。

- **01**: `CVE-2017-9798` (Optionsbleed) — `.htaccess` `<Limit>` の未登録メソッド拒否
- **02**: `CVE-2017-15715` — `<FilesMatch>` 単一行正規表現への `PCRE_DOLLAR_ENDONLY` 付与
- **03**: `CVE-2017-15710` — `mod_authnz_ldap` `Accept-Language` 境界外書き込み修正
- **04**: `CVE-2018-1312` — `mod_auth_digest` nonce 乱数シークレット初期化修正
- **05**: `CVE-2019-0220` — `ap_location_walk` 前の連続スラッシュ正規化（`ap_no2slash`）
- **06**: `CVE-2019-10092` — `mod_proxy` エラーページの URI 反射 XSS 除去
- **07**: `CVE-2021-39275` — `ap_escape_quotes()` ヒープオーバーフロー修正
- **08**: `CVE-2022-22720` — `ap_discard_request_body()` 失敗時の Keep-Alive 強制クローズ（Request Smuggling 対策）
- **09**: `CVE-2022-31813` — `mod_proxy_http` の `Connection:` hop-by-hop 削除後に `X-Forwarded-*` を付与
- **10**: `CVE-2023-25690` / `CVE-2020-1927` / `CVE-2019-10098` — `mod_proxy` / `mod_rewrite` の CR/LF・制御文字・プロトコル相対 `//` 拒否
- **11**: `CVE-2024-38474` / `CVE-2024-38475` / `CVE-2024-38476` / `CVE-2024-39573` — `mod_rewrite` の後方参照 `?` 分割・DocumentRoot 外ファイル漏洩・未信頼 `proxy:` 注入・バックエンド `Content-Type` 内部ハンドラ起動を遮断
- **12**: `CVE-2025-49812` — `SSLEngine Optional`（RFC 2817 TLS アップグレード）無効化
- **OpenSSL 3.5.x 対応**: `httpd-2.2.34-openssl111-3.patch`（TLS 1.0〜1.2、`SSL_OP_NO_TLSv1_3` により 2.2 系 `SSLRequire` 再ネゴシエーションを安定化＋TLS 1.3 系 `CVE-2025-23048` を構造上回避）
- **PHP 5.2.17-SecPatched**: `patches/php-5.2.17/security/01..12,99`（詳細は [`../../patches/php-5.2.17/README.md`](../../patches/php-5.2.17/README.md)）

## ビルド手順（リポジトリルートから実行）

```bash
# 1. Docker イメージビルド（AlmaLinux 10 x86_64_v2）
docker build -f secpatched/almalinux10-httpd22/Dockerfile \
  -t tukiyo3/mysql4.0php5.2:almalinux10-httpd22-x86_64 .

# 2. RPM をホストへ取り出す
mkdir -p rpm.almalinux10-httpd22.x86_64
docker run --rm -v "$(pwd)/rpm.almalinux10-httpd22.x86_64:/out" \
  tukiyo3/mysql4.0php5.2:almalinux10-httpd22-x86_64 \
  bash -c 'cp -a /build/* /out/'
```

## インストール・起動手順（AlmaLinux 10 実機 / コンテナ）

```bash
# 1. 依存パッケージと RPM 群を導入
dnf install -y epel-release
dnf install -y \
  apr apr-util expat zlib openssl libxml2 libpng libjpeg-turbo freetype mhash ncurses-libs libxcrypt \
  rpm.almalinux10-httpd22.x86_64/opt-httpd22-*.rpm \
  rpm.almalinux10-httpd22.x86_64/local-php-httpd22-*.rpm \
  rpm.almalinux10-openssl3.x86_64/local-pear-*.rpm \
  rpm.almalinux10-openssl3.x86_64/opt-libmcrypt-*.rpm \
  rpm.almalinux10-openssl3.x86_64/opt-mysql4-*.rpm \
  rpm.almalinux10-openssl3.x86_64/opt-openssl-allow-expired-*.rpm

# 2. 初回のみ PHP 設定テンプレートをコピー（既存設定がある場合は上書きしない）
cp -an /usr/share/doc/local-php/etc-samples/php.ini /etc/php.ini
cp -an /usr/share/doc/local-php/etc-samples/php.d /etc/

# 3. 期限切れ・SHA-1・TLS 1.0 証明書を opt-httpd22 のみで許可する場合
mkdir -p /etc/systemd/system/opt-httpd22.service.d
cp -a /usr/share/doc/opt-httpd22/opt-httpd22-openssl-allow-expired.conf.example \
      /etc/systemd/system/opt-httpd22.service.d/10-openssl-allow-expired.conf
systemctl daemon-reload

# 4. 構文確認 & 起動（OS 標準 httpd と同時起動しないよう注意）
/opt/httpd22/bin/httpd -v
/opt/httpd22/bin/httpd -t
systemctl disable --now httpd 2>/dev/null || true
systemctl enable --now opt-httpd22
```

### Apache 2.2 既存設定を移行する際のポイント
- `SSLCipherSuite` で SHA-1 / TLS 1.0 を許可する場合は、`opt-openssl-allow-expired` 側（`/opt/openssl-allow-expired/openssl.cnf`）で `SECLEVEL=0`・`rh-allow-sha1-signatures = yes` が有効ですが、Apache 側の `SSLCipherSuite` にも `@SECLEVEL=0`（例: `DEFAULT:@SECLEVEL=0` や `ALL:!ADH:!EXPORT56:RC4+RSA:+HIGH:+MEDIUM:+LOW:@SECLEVEL=0`）を併記すると確実です。
- `LoadModule php5_module modules/libphp5.so` を `/opt/httpd22/conf/httpd.conf` に記述（サンプルは `/usr/share/doc/local-php/etc-samples/httpd22-php52.conf`）。
- インストール後の詳細・パッチ一覧の確認:
  ```bash
  rpm -qi opt-httpd22 local-php-httpd22
  rpm -q --changelog opt-httpd22
  cat /usr/share/doc/opt-httpd22/README.patches.md
  ```
