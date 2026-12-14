# Amazon Linux 2027 (`aarch64` / `x86_64` / Public Preview) 段階移行・先行検証ガイド

**Amazon Linux 2027 Public Preview（`aarch64` AWS Graviton・`x86_64` 両対応 / `dnf5` / GCC 16 / OpenSSL 3.5.8）** 向けの移行・先行検証ガイドです。

> **現時点の位置づけ（重要）**  
> Amazon Linux 2027 は **Public Preview（プレビュー版）** です。今すぐの本番投入は **AlmaLinux 10（GA, 2035年まで）** または **Amazon Linux 2023（GA, 2029年まで）** を推奨します。本ガイドは、**2029年以降の AL2023 後継（`x86_64` / Graviton `arm64`）を見据えた先行検証用**として活用してください。

---

## Amazon Linux 2027 特有のポイント（他 OS との違い）

1. **パッケージマネージャは `dnf5`**。
2. **公式 `mod_ssl` の既定は AWS-LC 版（`mod_ssl-awslc.so`）だが、OpenSSL 3 リンク版（`mod_ssl-ossl.so`）も標準同梱されている**。
   - `/etc/httpd/conf.modules.d/00-ssl.conf` で `mod_ssl-ossl.so` に切り替えるだけで（`%config(noreplace)` のため `dnf5 upgrade` でも上書きされない）、**Apache 2.4 / `mod_ssl` を一切ソースビルドせずに** `opt-openssl-allow-expired` と組み合わせて期限切れ SHA-1 / TLS 1.0 / `SSLVerifyClient require` が動作します。
3. **アーキテクチャ移行（`x86_64` → `aarch64` / Graviton）時の注意**:
   - PHP スクリプト・PEAR はそのまま移行できますが、MySQL 4.0 のデータ移行はバイナリコピーではなく **`mysqldump`（`--default-character-set=sjis` 等）による論理ダンプ／リストア** を推奨します（MyISAM / InnoDB フォーマットやアラインメント差の回避）。
4. **AL2027 標準リポジトリの PHP は `php8.5-*`（`php8.5.13`）**:
   - 将来 AL2027 上で OS 標準 PHP 8.5 へ移行する場合は、`php84-almalinux10/ext-mysql40/` を `php8.5-devel`（`phpize`）向けに検証・ビルドして接続します。

---

## 段階移行ロードマップ（AL2023 / CentOS → AL2027）

```text
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 0: 現行サーバ（CentOS 5/6 または AL2023）の稼働中                    │
│   ・mysqldump で DB 論理ダンプ取得（--default-character-set=sjis 等）      │
└─────────────────────────────────────┬──────────────────────────────────────┘
                                      │ AL2027 (aarch64 / x86_64) 検証環境構築
                                      ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 1: Amazon Linux 2027 ＋ PHP 5.2.17-SecPatched 先行検証               │
│   ・dnf5 で local-php / local-pear / opt-libmcrypt / opt-mhash /           │
│     opt-mysql4 / opt-openssl-allow-expired を導入                          │
│   ・/etc/httpd/conf.modules.d/00-ssl.conf を mod_ssl-ossl.so へ切替        │
│   ・httpd.service drop-in で /opt/openssl-allow-expired を有効化           │
│   ★無改造アプリ・期限切れ mTLS・AL2027 上の MySQL 4.0 動作を検証           │
└─────────────────────────────────────┬──────────────────────────────────────┘
                                      │ AL2027 GA 後・PHP モダン化へ
                                      ▼
┌────────────────────────────────────────────────────────────────────────────┐
│ Phase 2〜3（将来 / GA 後）: AL2027 標準 php8.5-fpm への移行                │
│   ・scan_php52_compat.php で既存 PHP コードを修正                          │
│   ・php8.5-devel で mysql40.so 互換拡張をビルドし php8.5-fpm へ切替        │
│   ・local-php / local-pear 撤去、Apache MPM を mpm_event へ戻す            │
└────────────────────────────────────────────────────────────────────────────┘
```

---

## Phase 1 詳細構成図（Amazon Linux 2027 `aarch64` / `x86_64`）

```text
[Amazon Linux 2027 (aarch64 / x86_64)]

  クライアント (TLS 1.0 / SHA-1 / 期限切れ CA・クライアント証明書)
     │
     ▼
  ┌──────────────────────────────────────────────────────────────────────┐
  │ OS 標準 Apache 2.4 (/usr/sbin/httpd, mpm_prefork)                    │
  │  /etc/httpd/conf.modules.d/00-ssl.conf:                              │
  │    LoadModule ssl_module modules/mod_ssl-ossl.so  ← 公式同梱品へ切替 │
  │  systemd drop-in:                                                    │
  │    LD_LIBRARY_PATH=/opt/openssl-allow-expired/lib64                  │
  │    OPENSSL_CONF=/opt/openssl-allow-expired/openssl.cnf               │
  │                                                                      │
  │  mod_ssl-ossl.so ──▶ mod_php5 (local-php-5.2.17-2.sec202612.amzn2027)│
  │       │                ├── /etc/php.ini, /etc/php.d/                 │
  │       │                ├── opt-libmcrypt / opt-mhash                 │
  │       │                ├── local-pear (/usr/local/pear)              │
  │       │                └── opt-mysql4 (4.0.30-Y2106-local)           │
  └───────┼──────────────────────────────────────────────────────────────┘
          ▼
  /opt/openssl-allow-expired (3.5.8, httpd 専用隔離)

  [sshd / dnf5 / curl / /usr/bin/openssl] ──▶ OS 公式 openssl-libs / aws-lc-libs
```

### 実施コマンド（Phase 1）

```bash
# 1. RPM 一式と OS 標準 Apache 2.4 / mod_ssl を導入（<arch> は aarch64 または x86_64）
dnf5 install -y --setopt=install_weak_deps=False ./rpm.al2027.<arch>/*.rpm httpd mod_ssl

# 2. PHP / Apache 設定サンプルを配置し、MPM を prefork へ切替
cp -a /usr/share/doc/local-php/etc-samples/php.ini /etc/php.ini
cp -a /usr/share/doc/local-php/etc-samples/php.d /etc/
cp -a /usr/share/doc/local-php/etc-samples/httpd/conf.d/php.conf /etc/httpd/conf.d/
cp -a /usr/share/doc/local-php/etc-samples/httpd/conf.modules.d/10-php52.conf /etc/httpd/conf.modules.d/
sed -i 's/^LoadModule mpm_event_module/#LoadModule mpm_event_module/; s/^#LoadModule mpm_prefork_module/LoadModule mpm_prefork_module/' /etc/httpd/conf.modules.d/00-mpm.conf

# 3. AL2027 公式 mod_ssl を AWS-LC 版から OpenSSL 版 (mod_ssl-ossl.so) へ切替
sed -i 's|^LoadModule ssl_module modules/mod_ssl-awslc.so|#LoadModule ssl_module modules/mod_ssl-awslc.so|; s|^#LoadModule ssl_module modules/mod_ssl-ossl.so|LoadModule ssl_module modules/mod_ssl-ossl.so|' /etc/httpd/conf.modules.d/00-ssl.conf

# 4. 期限切れ証明書・SHA-1・TLS 1.0 が必要な場合のみ httpd drop-in を有効化
mkdir -p /etc/systemd/system/httpd.service.d
cp /usr/share/doc/opt-openssl-allow-expired/httpd-openssl-allow-expired.conf.example \
   /etc/systemd/system/httpd.service.d/10-openssl-allow-expired.conf
systemctl daemon-reload
systemctl enable --now httpd
```

### 確認コマンド

```bash
# PHP 5.2.17-SecPatched 確認（exif=NO, PEAR DB 正常）
/usr/local/php/bin/php -v

# httpd が OpenSSL 版 mod_ssl と /opt/openssl-allow-expired をロードしているか確認
sudo grep -E 'mod_ssl|lib(ssl|crypto)' /proc/$(pgrep -o httpd)/maps | awk '{print $6}' | sort -u
# → /usr/lib64/httpd/modules/mod_ssl-ossl.so
# → /opt/openssl-allow-expired/lib64/libcrypto.so.3
# → /opt/openssl-allow-expired/lib64/libssl.so.3
```

---

## 関連ドキュメント

- [`secpatched/al2027/README.md`](../secpatched/al2027/README.md)
- [`docs/almalinux10-migration-guide.md`](almalinux10-migration-guide.md)
- [`docs/al2023-migration-guide.md`](al2023-migration-guide.md)
- [`docs/almalinux10-mysql4-operations.md`](almalinux10-mysql4-operations.md)
