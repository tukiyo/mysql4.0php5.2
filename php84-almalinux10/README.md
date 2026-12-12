# AlmaLinux 10 標準 AppStream PHP 8.4 + MySQL 4.0 互換環境一式

**Remi 等の外部リポジトリを一切使わず**、AlmaLinux 10 標準 AppStream の `php8.4-*`（`x86_64_v2` / `x86-64-v3` / `aarch64` 共通）上で、PHP 5.2.17 時代の既存アプリを極力無改造のまま動かし、MySQL 4.0 へ直結するための互換環境です。

## 設計ポリシー（OS アップデート耐性）

1. **AppStream 標準パッケージのみ使用**: `php8.4-cli`, `php8.4-fpm`, `php8.4-devel`, `php8.4-mbstring` 等のみ（Remi 不要）。
2. **PHP 8.4 本体へ一切パッチを当てない**: `dnf upgrade php8.4-*` のマイナー更新・セキュリティ修正を安全に適用可能。
3. **完全分離＆シンボル隔離**:
   - `mysql40.so` は MySQL 4.0.30 の `libmysqlclient.a`（`-fPIC`, `--without-openssl`, `-O1 -fwrapv -fno-strict-aliasing`）を **静的リンクで内部へ閉じ込め**、さらに `-Wl,-Bsymbolic -Wl,--exclude-libs,ALL -Wl,--version-script=mysql40.sym` により `get_module` 以外を全非公開化。OS 標準の `libmariadb` / `php8.4-mysqlnd` / OpenSSL 3 と同一プロセス内で共存してもシンボル衝突しません。
   - `php8.4-*` 更新後は `/usr/local/sbin/rebuild_mysql40.sh` のワンコマンドで `phpize` 再ビルド・配置・疎通確認まで完結します。

## ディレクトリ構成

```text
php84-almalinux10/
├── Dockerfile                        # AppStream php8.4-* のみでビルド＆RPM化
├── ext-mysql40/
│   ├── config.m4                     # 静的 libmysqlclient.a + シンボル隔離リンク
│   ├── mysql40.sym                   # get_module / mysql40_module_entry のみ公開
│   ├── php_mysql40.h
│   ├── mysql40.c                     # PHP 8.4 Zend API 準拠の mysql_* C 拡張（本物の resource 返却）
│   └── 40-mysql40.ini                # /etc/php.d/40-mysql40.ini
├── compat/
│   ├── php52_compat.php              # auto_prepend_file 用ポリフィル (ereg/split/each/create_function/mhash/mcrypt 等)
│   ├── 99-php52-compat.ini           # auto_prepend_file・文字コード・エラー抑制設定
│   ├── scan_php52_compat.php         # 配列クォートなしキー ($arr[key])・foo(&$a) 等のトークン解析スキャナ＆--fix
│   └── pear/{PEAR.php,DB.php,DB/mysql.php}  # PHP 8.4 対応 PEAR::DB (mysql40.so 直結)
├── scripts/
│   └── rebuild_mysql40.sh            # dnf upgrade 後のワンコマンド再ビルド＆疎通確認スクリプト
└── rpm/
    ├── php8.4-mysql40.spec
    ├── php8.4-php52-compat.spec
    └── package-rpms.sh
```

## 導入手順（AlmaLinux 10）

```bash
# 1. AlmaLinux 10 標準 AppStream の PHP 8.4 を導入
dnf install -y php8.4-cli php8.4-fpm php8.4-devel php8.4-mbstring php8.4-gd php8.4-xml

# 2. mysql40.so と PHP 5.2 互換キットを導入
dnf install -y rpm.almalinux10-php84-appstream.x86_64/php8.4-mysql40-*.rpm \
               rpm.almalinux10-php84-appstream.x86_64/php8.4-php52-compat-*.rpm

# 3. 既存 PHP 5.2 コードの事前スキャン（クォートなしキー・&$a・波括弧オフセット等）
scan_php52_compat.php --check /var/www/html
# 安全な機械修正を適用する場合（.php52bak バックアップ作成）:
scan_php52_compat.php --fix --fix-unquoted-keys /var/www/html
```

## PHP 8.4 マイナーアップデート (`dnf upgrade`) 後の追従

```bash
dnf upgrade -y "php8.4-*"
/usr/local/sbin/rebuild_mysql40.sh --restart
```

MySQL 4.0 への実疎通テストも同時に行う場合：

```bash
MYSQL40_TEST_HOST="127.0.0.1:3306" MYSQL40_TEST_USER="app" MYSQL40_TEST_PASS="secret" \
  /usr/local/sbin/rebuild_mysql40.sh --restart
```

## ビルド手順（リポジトリルートから）

```bash
docker build -f php84-almalinux10/Dockerfile \
  -t tukiyo3/mysql4.0php8.4-appstream:almalinux10 .
```
