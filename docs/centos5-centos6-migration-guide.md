# CentOS 5.11 (`i386`) / CentOS 6 (`x86_64`) SecPatched 適用・延命＆脱出ガイド

現在稼働中の **CentOS 5.11 (`i386`)** および **CentOS 6 (`x86_64`)** サーバに対して、既存設定やサービスへ極力影響を与えずに **PHP 5.2.17-SecPatched (`local-php-5.2.17-2.sec202612`)** および（必要時）**期限切れ証明書許可 OpenSSL RPM** を適用し、その後 AlmaLinux 8 / 9 / 10・Amazon Linux 2023 / 2027・Alpine Linux 3.25 へ安全に移行するための手順書です。

---

## 構成図（インプレース延命 → 次期 OS 脱出）

```text
================================================================================
 Step A: 現行 CentOS 5 / 6 のインプレース SecPatched 適用（既存 /etc/* 無改変）
================================================================================

  [適用前]                              [適用後]
  local-php-5.2.17-1   ── rpm -Uvh ──▶  local-php-5.2.17-2.sec202612
   (未パッチ 5.2.17)                     ・CVE 01..12 セキュリティバックポート済
                                         ・/etc/* ファイルは一切含まず上書きゼロ
                                         ・PEAR CLI は local-pear 側を維持
                                         ・exif 無効・bin/php のみ strip（従来準拠）
  local-pear-1.0-1     ── そのまま ──▶  local-pear-1.0-1 (Requires: local-php = 5.2.17)
  opt-mysql4-4.0.30-1  ── そのまま ──▶  opt-mysql4 (2106年対応が必要な場合のみ更新)
  OS openssl           ── 必要時 ────▶  期限切れ許可パッチ済 OS openssl RPM
                                         ・CentOS 5: openssl-0.9.8e-40.el5_11.i686.rpm
                                         ・CentOS 6: openssl-1.0.1e-58.el6.x86_64.rpm

                         │  【Step B】次期 OS へ段階移行（別ガイド参照）
                         ▼
   ・最有力（長期・汎用・PHP 8.4 対応）: docs/almalinux10-migration-guide.md
   ・x86-64-v2 環境・EOL 2032-05:        docs/almalinux9-migration-guide.md
   ・既存 EL8 / OpenSSL 1.1.1k 基盤:     docs/almalinux8-migration-guide.md
   ・AWS EC2 今すぐ本番:                 docs/al2023-migration-guide.md
   ・AWS 先行検証 (aarch64 / x86_64):    docs/al2027-migration-guide.md
   ・超軽量コンテナ (musl / .apk):       docs/alpine-migration-guide.md
```

---

## Step 1: 適用前の事前確認（必須）

既存サーバ上で現在のパッケージ構成・アーキテクチャ・拡張ディレクトリを確認します。

```bash
# 1. 導入済み local-php / local-pear / opt-mysql4 / openssl の確認
rpm -q --qf '%{name}-%{version}-%{release}.%{arch}\n' local-php local-pear opt-mysql4 openssl httpd mod_ssl

# 2. PHP 拡張ディレクトリの確認（no-debug-non-zts-20060613 であること）
/usr/local/php/bin/php-config --extension-dir

# 3. 既存 local-php RPM やバイナリの念のためバックアップ確認
ls -lh /usr/local/php/bin/php /usr/lib*/httpd/modules/libphp5.so
```

---

## Step 2: `local-php` 単体アップグレード（最小変更）

`/etc/php.ini`・`/etc/php.d/*`・`/etc/httpd/conf.d/*` および `local-pear` には一切触れず、**`local-php` 1 パッケージのみ**を差し替えます。

### CentOS 5.11 (`i386`) の場合
```bash
rpm -Uvh rpm.centos5-secpatched.i386/local-php-5.2.17-2.sec202612.i386.rpm
service httpd restart
```

### CentOS 6 (`x86_64`) の場合
```bash
rpm -Uvh rpm.centos6-secpatched.x86_64/local-php-5.2.17-2.sec202612.el6.x86_64.rpm
service httpd restart
```

### 適用後の確認
```bash
# バージョン表記・更新履歴・適用済みパッチの確認
/usr/local/php/bin/php -v
# → PHP 5.2.17-SecPatched (5.2.17+sec202612)
rpm -qi local-php
rpm -q --changelog local-php | head -n 15
cat /usr/share/doc/local-php/CHANGELOG.md

# 主要拡張・PEAR DB・セキュリティ修正の簡易チェック
/usr/local/php/bin/php -m
/usr/local/php/bin/php -r 'require "DB.php"; echo "DB=", class_exists("DB")?"OK":"NG", " max_input_vars=", ini_get("max_input_vars"), "\n";'
```

> **運用上の注意（`max_input_vars`）**  
> CVE-2011-4885 対策により `max_input_vars` の既定値が `1000` になります（従来は無制限）。1 画面で 1000 項目以上の POST フォームを扱うアプリがある場合は、`/etc/php.d/custom.ini` などに `max_input_vars = 5000` 等を追記して `service httpd restart` してください。

### 切り戻し方法（旧 `local-php-5.2.17-1` へ戻す場合）
```bash
rpm -Uvh --oldpackage local-php-5.2.17-1.<arch>.rpm
service httpd restart
```

---

## Step 3: （必要時のみ）期限切れ証明書許可パッチ済み `openssl` RPM の適用

自己署名 CA / サーバ証明書 / クライアント証明書の有効期限切れで Apache の `error_log` に `Certificate Verification: Error (10): certificate has expired` が出る環境のみ適用します。

### CentOS 5.11 (`i686`) の場合
詳細は [`files.centos5/allow_expired_certificates/openssl-0.9.8e-40/README.md`](../files.centos5/allow_expired_certificates/openssl-0.9.8e-40/README.md) を参照してください。
```bash
# アーキテクチャが openssl-0.9.8e-40.el5_11.i686 であることを確認してから適用
rpm -q --qf '%{name}-%{version}-%{release}.%{arch}\n' openssl
rpm -Uvh --force files.centos5/allow_expired_certificates/openssl-0.9.8e-40/dist/openssl-0.9.8e-40.el5_11.i686.rpm
service httpd restart
```

### CentOS 6 (`x86_64`) の場合
詳細は [`files.centos6/allow_expired_certificates/openssl-1.0.1e-58/README.txt`](../files.centos6/allow_expired_certificates/openssl-1.0.1e-58/README.txt) を参照してください。
```bash
rpm -Uvh --force files.centos6/allow_expired_certificates/openssl-1.0.1e-58/dist/openssl-1.0.1e-58.el6.x86_64.rpm
service httpd restart
```

### 適用後の確認（CentOS 5 / 6 共通）
```bash
# 1. 自前リビルド RPM かどうか確認（Vendor: (none) / Signature: (none)）
rpm -qi openssl | grep -E "^(Name|Version|Release|Vendor|Build Date|Signature)"

# 2. 期限切れ証明書を検証（error 10 が出ずに 1行で ": OK" が返れば適用済み）
sudo openssl verify -CAfile /path/to/ca.crt /path/to/server.crt
```

---

## Step 4: 次期 OS（AlmaLinux / Amazon Linux / Alpine）へ脱出するための事前準備

CentOS 5 / 6 はすでに OS 自体が EOL のため、SecPatched で延命している間に以下を準備して次期 OS へ移行します。

1. **MySQL 4.0 設定とダンプ取得**:
   - 本番 `my.cnf`（`default-character-set`、`thread_cache`、`max_connections`、`innodb_buffer_pool_size` 等）を控える。
   - SJIS / EUC-JP 環境では `mysqldump --default-character-set=sjis --quick` 等で文字化けなくダンプを取得する。
2. **Apache / SSL 設定の棚卸し**:
   - `SSLVerifyClient require` を使っている VirtualHost・CA 証明書・クライアント証明書の有効期限を確認する。
3. **PHP 5.2 稼働中に安全に直せるコード整理（任意）**:
   - PHP 5.2 でも影響が出ない修正（クォートなし配列キー `$arr[key]` → `$arr['key']` 等）を先に進めておくと、将来の PHP 8.4 移行（[`docs/almalinux10-migration-guide.md`](almalinux10-migration-guide.md)）がスムーズになります。

---

## 関連ドキュメント

- [`secpatched/centos5.i386/README.md`](../secpatched/centos5.i386/README.md) / [`secpatched/centos6/README.md`](../secpatched/centos6/README.md)
- [`docs/almalinux10-migration-guide.md`](almalinux10-migration-guide.md)（最有力・長期移行先）
- [`docs/almalinux9-migration-guide.md`](almalinux9-migration-guide.md)（AlmaLinux 9 移行先）
- [`docs/almalinux8-migration-guide.md`](almalinux8-migration-guide.md)（AlmaLinux 8 移行先）
- [`docs/al2023-migration-guide.md`](al2023-migration-guide.md)（AWS EC2 移行先）
- [`docs/al2027-migration-guide.md`](al2027-migration-guide.md)（AWS 先行検証・`aarch64` / `x86_64`）
- [`docs/alpine-migration-guide.md`](alpine-migration-guide.md)（Alpine Linux 3.25 コンテナ移行先）
