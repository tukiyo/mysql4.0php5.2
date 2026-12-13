# CentOS 5/6 → AlmaLinux 10 (PHP 5.2) → AlmaLinux 10 (PHP 8.4) 段階移行ガイド

CentOS 5/6 上のレガシー環境（PHP 5.2.17 + MySQL 4.0 + 期限切れ/SHA-1/TLS 1.0 証明書）から、**一度にすべてを変えずにリスクを分離しながら** AlmaLinux 10 + OS 標準 PHP 8.4 へ段階移行するための全体構成図と手順書です。

> **基本方針（迷わないための鉄則）**  
> **「OS 移行（Phase 1）」と「PHP 8.4 移行（Phase 2〜3）」を必ず分ける。**  
> まず AlmaLinux 10 上で既存 PHP 5.2 アプリを無改造のまま安定稼働させてから、同じ AlmaLinux 10 基盤の上で PHP 8.4 へ切り替えることで、障害発生時の切り分けと切り戻しが確実になります。

---

## 全体ロードマップ（Phase 0 → Phase 3）

```text
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 0: 現行サーバ（CentOS 5 / 6）の緊急セキュリティ延命                  │
│   ・local-php-5.2.17-2.sec202612 を単体 rpm -Uvh（CVE 01..12 対策）        │
│   ・必要時は files.centos5/ または files.centos6/ のパッチ済 openssl 併用   │
└─────────────────────────────────────┬──────────────────────────────────────┘
                                      │ OS のみ刷新（PHP アプリは無改造）
                                      ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 1: AlmaLinux 10 ＋ PHP 5.2.17-SecPatched（無改造で OS 移行完了）     │
│   ・Apache 2.4 (prefork + mod_php5) + local-php + local-pear               │
│   ・opt-mysql4 (4.0.30-Y2106-local) + opt-openssl-allow-expired            │
│   ★ここで OS・ネットワーク・期限切れ mTLS・MySQL 4.0 チューニングを安定化   │
└─────────────────────────────────────┬──────────────────────────────────────┘
                                      │ OS・DB・証明書は固定のまま PHP 検証
                                      ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 2: AlmaLinux 10 上で PHP 8.4 (php8.4-fpm + mysql40.so) を並行検証    │
│   ・scan_php52_compat.php で既存 PHP ソースの非互換箇所を検出・最小修正     │
│   ・検証系（推奨: 別 AlmaLinux 10、または設定分離した同居 VirtualHost）で   │
│     AppStream php8.4-fpm + mysql40.so + php52_compat.php の動作確認        │
└─────────────────────────────────────┬──────────────────────────────────────┘
                                      │ アプリ動作確認後に PHP のみ切替
                                      ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 3: AlmaLinux 10 ＋ OS 標準 PHP 8.4 本番稼働（PHP 5.2 廃止）          │
│   ・Apache 2.4 (mpm_event) → php8.4-fpm (Remi 不要・PHP 本体無改造)        │
│   ・local-php / local-pear を削除（opt-openssl-allow-expired は継続可）     │
│   ・将来の dnf upgrade php8.4-* 後は rebuild_mysql40.sh --restart で追従    │
└─────────────────────────────────────┬──────────────────────────────────────┘
                                      │ （任意・長期計画）
                                      ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 4（将来）: MySQL 4.0 脱却（PDO/mysqli 化）・期限切れ CA / TLS 刷新   │
└────────────────────────────────────────────────────────────────────────────┘
```

---

## フェーズ別 詳細構成図と実施手順

### Phase 0: 現行サーバ（CentOS 5 / 6）の先行セキュリティ対策

AlmaLinux 10 移行の準備期間中、現行サーバの脆弱性（CVE 01..12）を最小変更で塞ぎます。

```text
[CentOS 5 (i386) / CentOS 6 (x86_64)]
  Apache 2.2 (mod_ssl) ──▶ local-php-5.2.17-2.sec202612 (/etc/* 非含有)
       │                         ├── /usr/local/pear (既存 local-pear 維持)
       ▼                         └── MySQL 4.0 (既存そのまま)
  OS openssl (必要時は files.centos5/ または files.centos6/ のパッチ済 RPM)
```

1. **PHP 単体アップグレード（既存 `/etc/php.ini` 等には一切触れません）**:
   ```bash
   # CentOS 6 の例（CentOS 5 は rpm.centos5-secpatched.i386/local-php-*.i386.rpm）
   rpm -Uvh local-php-5.2.17-2.sec202612.el6.x86_64.rpm
   service httpd restart
   ```
2. **確認**:
   ```bash
   /usr/local/php/bin/php -v   # PHP 5.2.17-SecPatched (5.2.17+sec202612)
   ```
   ※ `max_input_vars` の既定値が `1000` になるため、巨大な POST フォームがある場合は `/etc/php.d/custom.ini` で調整します。

---

### Phase 1: AlmaLinux 10 上で PHP 5.2.17-SecPatched を稼働（OS 移行）

まず **PHP ソースを一切改造せず**、AlmaLinux 10 上で現行アプリを完全に動かします。

```text
[AlmaLinux 10 (x86_64_v2 / x86_64)]  ── Phase 1: OS 移行完了状態 ──

  クライアント (TLS 1.0 / SHA-1 / 期限切れ CA・クライアント証明書)
     │
     ▼
  ┌─────────────────────────────────────────────────────────────────────┐
  │ OS 標準 Apache 2.4 (/usr/sbin/httpd, mpm_prefork)                   │
  │  systemd drop-in:                                                   │
  │    LD_LIBRARY_PATH=/opt/openssl-allow-expired/lib64                 │
  │    OPENSSL_CONF=/opt/openssl-allow-expired/openssl.cnf              │
  │                                                                     │
  │  ┌──────────────────────┐       ┌────────────────────────────────┐  │
  │  │ OS 標準 mod_ssl.so   │──────▶│ mod_php5 (local-php)           │  │
  │  │ ・SSLVerifyClient    │       │  libphp5.so (5.2.17-SecPatched)│  │
  │  │ ・DEFAULT:@SECLEVEL=0│       │  /etc/php.ini, /etc/php.d/     │  │
  │  └──────────┬───────────┘       └───────┬───────────────┬────────┘  │
  └─────────────┼───────────────────────────┼───────────────┼───────────┘
                │                           │               │
                ▼                           ▼               ▼
  ┌────────────────────────────┐  ┌────────────────┐  ┌─────────────────────┐
  │ /opt/openssl-allow-expired │  │ local-pear     │  │ opt-mysql4          │
  │ (httpd 専用・OS 本体は隔離)│  │ /usr/local/pear│  │ 4.0.30-Y2106-local  │
  └────────────────────────────┘  └────────────────┘  │ thread_cache >= 64  │
                                                      │ LimitNOFILE=65536   │
  [sshd / dnf / curl] ──▶ OS 公式 openssl-libs (安全) └─────────────────────┘
```

#### 実施手順（Phase 1）

1. **RPM 一式を導入**（詳細は [`secpatched/almalinux10/README.md`](../secpatched/almalinux10/README.md)）:
   ```bash
   dnf install -y epel-release
   dnf install -y --setopt=install_weak_deps=False ./rpm.almalinux10-openssl3.x86_64/*.rpm httpd mod_ssl
   ```
2. **PHP / Apache 設定を配置し、MPM を `prefork` に切替**:
   ```bash
   cp -a /usr/share/doc/local-php/etc-samples/php.ini /etc/php.ini
   cp -a /usr/share/doc/local-php/etc-samples/php.d /etc/
   cp -a /usr/share/doc/local-php/etc-samples/httpd/conf.d/php.conf /etc/httpd/conf.d/
   cp -a /usr/share/doc/local-php/etc-samples/httpd/conf.modules.d/10-php52.conf /etc/httpd/conf.modules.d/
   sed -i 's/^LoadModule mpm_event_module/#LoadModule mpm_event_module/; s/^#LoadModule mpm_prefork_module/LoadModule mpm_prefork_module/' /etc/httpd/conf.modules.d/00-mpm.conf
   ```
3. **期限切れ証明書 / SHA-1 / TLS 1.0 が必要な場合のみ `httpd` drop-in を有効化**:
   ```bash
   mkdir -p /etc/systemd/system/httpd.service.d
   cp /usr/share/doc/opt-openssl-allow-expired/httpd-openssl-allow-expired.conf.example \
      /etc/systemd/system/httpd.service.d/10-openssl-allow-expired.conf
   systemctl daemon-reload
   systemctl enable --now httpd
   ```
4. **MySQL 4.0 の AlmaLinux 10 長期運用設定を適用**:
   - 必ず [`docs/almalinux10-mysql4-operations.md`](almalinux10-mysql4-operations.md) を確認し、`thread_cache`（`64`〜`1024`）・`MALLOC_ARENA_MAX=4`・`LimitNOFILE=65536` を設定する。
5. **Phase 1 完了条件**:
   - 既存アプリが PHP 5.2 のまま AlmaLinux 10 上で全機能動作すること。
   - `/proc/$(pgrep -o httpd)/maps` で `httpd` が `/opt/openssl-allow-expired/lib64/` を読み込み、一方で `/usr/bin/openssl` や `dnf upgrade` は正常・厳格なままであること。

---

### Phase 2: AlmaLinux 10 上での PHP 8.4 並行検証・事前コードスキャン

Phase 1 で OS 基盤が安定した状態で、PHP 8.4（OS 標準 AppStream `php8.4-fpm` + `mysql40.so` + `php52_compat.php`）への移行検証を行います。

> **重要（`/etc/php.ini`・`/etc/php.d/` の衝突注意）**  
> `local-php`（PHP 5.2）と OS 標準 `php8.4-*` はどちらも既定で `/etc/php.ini` と `/etc/php.d/` を参照します。  
> そのため、**検証用の別 AlmaLinux 10（パターン A）で行うのが最も安全**です。1 台で共存させる場合は必ずパターン B の設定分離を行ってください。

#### パターン A（推奨）: AlmaLinux 10 を 2 系統（PHP 5.2 系 / PHP 8.4 系）で並走検証

```text
  [AlmaLinux 10 (本番: PHP 5.2)]       [AlmaLinux 10 (新系/検証: PHP 8.4)]
   Apache 2.4 (prefork + mod_php5)      Apache 2.4 (mpm_event)
     │                                    │  SetHandler proxy:unix:/run/php-fpm/www.sock
     │                                    ▼
     │                                  OS 標準 php8.4-fpm (Remi 不要)
     │                                    ├── /etc/php.d/40-mysql40.ini (mysql40.so)
     │                                    └── /etc/php.d/99-php52-compat.ini
     │                                          ├── auto_prepend_file: php52_compat.php
     │                                          ├── PEAR::DB (PHP 8.4 対応版)
     │                                          └── SJIS 時: zend.multibyte=On
     │                                                       zend.script_encoding=SJIS
     │                                                       internal_encoding=SJIS
     └──────────────┬─────────────────────┘
                    ▼
           MySQL 4.0 (opt-mysql4 / 既存 DB)
```

#### パターン B（1 台同居が必要な場合）: Apache VirtualHost / パス単位での共存構成

```text
  [単一の AlmaLinux 10]
   OS 標準 Apache 2.4 (mpm_prefork)
     │
     ├── 本番 VirtualHost (例: app.example.com)
     │     └── mod_php5 (local-php 5.2.17) ──▶ /etc/php.ini + /etc/php.d/
     │
     └── 検証 VirtualHost (例: php84.example.com)
           └── SetHandler "proxy:unix:/run/php-fpm/www.sock|fcgi://localhost"
                 └── php8.4-fpm (systemd drop-in で設定分離):
                       Environment="PHPRC=/etc/php84"
                       Environment="PHP_INI_SCAN_DIR=/etc/php84.d"
```

※ パターン B では `php8.4-fpm` の drop-in で `PHPRC=/etc/php84`・`PHP_INI_SCAN_DIR=/etc/php84.d` を指定し、`/etc/php.d/40-mysql40.ini`・`99-php52-compat.ini` を `/etc/php84.d/` へ移動することで `local-php` との INI 衝突を防げます。

#### 実施手順（Phase 2）

1. **PHP 8.4 環境の導入**（詳細は [`php84-almalinux10/README.md`](../php84-almalinux10/README.md)）:
   ```bash
   dnf install -y php8.4-cli php8.4-fpm php8.4-devel php8.4-mbstring php8.4-gd php8.4-xml
   dnf install -y rpm.almalinux10-php84-appstream.x86_64/php8.4-mysql40-1.0.1-1.el10.x86_64.rpm \
                  rpm.almalinux10-php84-appstream.x86_64/php8.4-php52-compat-1.0.1-1.el10.noarch.rpm
   ```
2. **既存 PHP 5.2 ソースの事前スキャン＆安全な機械修正**:
   ```bash
   # 1) まずは検出のみ（変更なし）
   scan_php52_compat.php --check /var/www/html

   # 2) クォートなし配列キー・呼び出し時参照渡し・波括弧オフセット等を自動修正（.php52bak 作成）
   scan_php52_compat.php --fix --fix-unquoted-keys /var/www/html
   # ※ .html を PHP として実行している環境では --include-html を追加
   ```
   - 機械修正できない構文エラー（`break`/`continue` 階層、PHP 8 の予約語衝突、`create_function` 内の特殊構文など）は `php -l` で一覧化して個別修正する。
3. **SJIS アプリの場合の必須文字コード設定確認**:
   - `/etc/php.d/99-php52-compat.ini` で以下 3 点をセットで有効化する（`internal_encoding = SJIS` が抜けると MySQL 4.0 の SJIS 文字列と UTF-8 リテラルが混在して文字化けします）：
     ```ini
     zend.multibyte = On
     zend.script_encoding = SJIS
     internal_encoding = SJIS
     ```
4. **疎通・負荷・長時間動作チェック**:
   - `php-fpm` 起動状態で主要画面・フォーム POST・バッチ CLI・セッション・文字コード（SJIS/EUC-JP）・MySQL 4.0 接続を検証する。

---

### Phase 3: AlmaLinux 10 上で PHP 8.4 へ本番切替・PHP 5.2 廃止

Phase 2 で全機能の動作が確認できたら、PHP 5.2 を外して **OS 標準 PHP 8.4 (`php8.4-fpm` + `mpm_event`)** を本番化します。

```text
[AlmaLinux 10 (x86_64_v2 / x86_64)]  ── Phase 3: PHP 8.4 移行完了状態 ──

  クライアント (TLS 1.0 / SHA-1 / 期限切れ証明書も必要に応じ継続対応可能)
     │
     ▼
  ┌─────────────────────────────────────────────────────────────────────┐
  │ OS 標準 Apache 2.4 (/usr/sbin/httpd, mpm_event)                     │
  │  ┌──────────────────────┐       ┌────────────────────────────────┐  │
  │  │ OS 標準 mod_ssl.so   │──────▶│ mod_proxy_fcgi                 │  │
  │  │ (必要時のみ /opt/    │       │  unix:/run/php-fpm/www.sock    │  │
  │  │  openssl-allow-exp.) │       └───────────────┬────────────────┘  │
  │  └──────────┬───────────┘                       │                   │
  └─────────────┼───────────────────────────────────┼───────────────────┘
                │ (必要時のみ継続)                   ▼
                ▼                         ┌─────────────────────────────┐
  ┌────────────────────────────┐          │ OS 標準 php8.4-fpm          │
  │ /opt/openssl-allow-expired │          │ (AppStream / 本体無改造)    │
  │ (httpd のみ・OS 本体は隔離)│          │  ├── php52_compat.php       │
  └────────────────────────────┘          │  ├── PEAR::DB (PHP 8.4 版)  │
                                          │  └── mysql40.so             │
                                          │       (libmysqlclient.a     │
                                          │        静的リンク＆シンボル隔離)
                                          └──────────────┬──────────────┘
                                                         │ MySQL 4.0
                                                         ▼
                                          ┌─────────────────────────────┐
                                          │ opt-mysql4 (/opt/mysql40)   │
                                          │ 4.0.30-Y2106-local          │
                                          │ thread_cache / LimitNOFILE  │
                                          └─────────────────────────────┘
```

#### 切替手順（Phase 1 のサーバをそのまま Phase 3 へ切り替える場合）

```bash
# 1. PHP 5.2 側の Apache モジュール設定と INI を退避・無効化
mkdir -p /root/backup-php52-etc
mv /etc/httpd/conf.modules.d/10-php52.conf /root/backup-php52-etc/
mv /etc/httpd/conf.d/php.conf              /root/backup-php52-etc/
mv /etc/php.ini /etc/php.d                 /root/backup-php52-etc/

# 2. AppStream PHP 8.4 + mysql40.so + PHP 5.2 互換キットを導入
dnf install -y php8.4-cli php8.4-fpm php8.4-devel php8.4-mbstring php8.4-gd php8.4-xml
dnf install -y rpm.almalinux10-php84-appstream.x86_64/php8.4-mysql40-1.0.1-1.el10.x86_64.rpm \
               rpm.almalinux10-php84-appstream.x86_64/php8.4-php52-compat-1.0.1-1.el10.noarch.rpm

# 3. Apache MPM を prefork → event へ戻し、php-fpm と httpd を起動
sed -i 's/^LoadModule mpm_prefork_module/#LoadModule mpm_prefork_module/; s/^#LoadModule mpm_event_module/LoadModule mpm_event_module/' /etc/httpd/conf.modules.d/00-mpm.conf
systemctl enable --now php-fpm
systemctl restart httpd

# 4. 動作確認後、不要になった PHP 5.2 パッケージを削除
#    ※ opt-openssl-allow-expired と opt-mysql4 はそのまま残す
dnf remove -y local-pear local-php
```

#### 切り戻し手順（万一 Phase 3 切替直後に問題が出た場合）

```bash
systemctl stop php-fpm
dnf remove -y php8.4-php52-compat php8.4-mysql40 "php8.4-*"
cp -a /root/backup-php52-etc/10-php52.conf /etc/httpd/conf.modules.d/
cp -a /root/backup-php52-etc/php.conf      /etc/httpd/conf.d/
cp -a /root/backup-php52-etc/php.ini       /etc/php.ini
cp -a /root/backup-php52-etc/php.d         /etc/php.d
sed -i 's/^LoadModule mpm_event_module/#LoadModule mpm_event_module/; s/^#LoadModule mpm_prefork_module/LoadModule mpm_prefork_module/' /etc/httpd/conf.modules.d/00-mpm.conf
systemctl restart httpd
```

#### Phase 3 移行後の定期アップデート運用（`dnf upgrade` 追従）

```bash
dnf upgrade -y
# php8.4-* が更新された場合のみ、1コマンドで mysql40.so を再ビルド＆疎通確認
/usr/local/sbin/rebuild_mysql40.sh --restart
```

---

## 関連ドキュメント

- [`secpatched/almalinux10/README.md`](../secpatched/almalinux10/README.md): Phase 1（`local-php` + `opt-openssl-allow-expired`）の詳細構築・検証手順
- [`php84-almalinux10/README.md`](../php84-almalinux10/README.md): Phase 2〜3（AppStream PHP 8.4 + `mysql40.so` + `php52_compat.php`）の詳細手順
- [`docs/almalinux10-mysql4-operations.md`](almalinux10-mysql4-operations.md): MySQL 4.0（`opt-mysql4`）長期運用時の必須チェック 5 点（`thread_cache`・`LimitNOFILE`・`MALLOC_ARENA_MAX` 等）
