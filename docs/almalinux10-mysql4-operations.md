# AlmaLinux 10 での MySQL 4.0（`opt-mysql4`）長期運用・移行チェックリスト

AlmaLinux 10（EL10 / glibc 2.39 / systemd 環境）上で MySQL 4.0.30（`4.0.30-Y2106-local`）および PHP 8.4 (`php-fpm` + `mysql40.so`) を長時間安定稼働させるために、移行時に必ず確認・調整すべきポイントです。

---

## 1. `thread_cache` の設定と glibc アリーナ制限（メモリリーク／OOM 対策・必須）

### 背景
AlmaLinux 10（glibc 2.39）環境で `mysqld 4.0.30` を **`thread_cache = 0`（デフォルト）** のまま高頻度で新規接続・切断を繰り返すと、接続スレッドの生成・破棄のたびにプロセス RSS が線形増加し、長時間稼働で OOM Kill に至る事象が確認されています。

### 対策
1. **`my.cnf` の `[mysqld]` に `thread_cache` を設定する**（ピーク同時接続数に合わせて `64`〜`1024` 程度）：
   ```ini
   [mysqld]
   thread_cache = 64
   # 同時接続数が多い環境では 256〜1024 を目安に調整
   ```
   稼働後は以下でスレッドキャッシュが効いているか確認できます（`Connections` に対して `Threads_created` がピーク接続数付近で頭打ちになっていれば正常）：
   ```sql
   SHOW VARIABLES LIKE 'thread_cache_size';
   SHOW STATUS LIKE 'Threads_%';
   SHOW STATUS LIKE 'Connections';
   ```
2. **systemd ユニットで `MALLOC_ARENA_MAX=4` を指定する**：
   多数のキャッシュ済みスレッドを常駐させる場合、glibc のスレッド毎 malloc アリーナ増加によるメモリ断片化を抑えられます。

---

## 2. systemd の FD 上限（`LimitNOFILE`）と OOM 保護（必須）

`max_connections` や `table_cache`（MyISAM は 1 テーブルあたりデータ・インデックスで 2 FD 消費）を大きく設定している環境では、systemd の既定 FD 上限のままだと起動時に `max_connections` が自動縮小されたり、`Too many open files` エラーが発生します。

### systemd ユニット設定例（`/etc/systemd/system/opt-mysqld.service`）

```ini
[Unit]
Description=MySQL 4.0 Server (opt-mysql4)
After=network.target

[Service]
Type=simple
User=mysql
Group=mysql
Environment="MALLOC_ARENA_MAX=4"
LimitNOFILE=65536
OOMScoreAdjust=-900
ExecStart=/opt/mysql40/libexec/mysqld --defaults-file=/etc/my.cnf
Restart=on-failure
RestartSec=5s

[Install]
WantedBy=multi-user.target
```

- `LimitNOFILE=65536`: 大規模な `max_connections`（数千）＋ `table_cache`（千単位）に十分な FD 上限を確保。
- `OOMScoreAdjust=-900`: 万一のメモリ逼迫時に `mysqld` が OOM Killer の優先対象になるのを防止。

---

## 3. メモリ設計の見直し（総消費量の見積もり）

旧サーバの `my.cnf` をそのまま移植する場合、64bit `opt-mysql4` でも大容量のバッファプール自体は動作しますが、新サーバの物理メモリ容量に対して過大になっていないか必ず再計算してください。

```text
概算メモリ使用量 ≒
  innodb_buffer_pool_size
+ key_buffer
+ query_cache_size
+ innodb_additional_mem_pool_size + innodb_log_buffer_size
+ (接続あたりバッファ × ピーク同時接続／キャッシュスレッド数)
```

- 特に `net_buffer_length`（MySQL 4.0 の上限は 1 MB に丸め）や `sort_buffer_size` が大きい設定で `thread_cache` を数百〜千単位にしている場合、スレッド群だけで数百 MB〜1 GB 以上を消費します。
- OS キャッシュ・PHP-FPM ワーカー・Web サーバ分の余裕を残し、DB 合計が物理メモリの **60〜75% 以内** に収まるよう `innodb_buffer_pool_size` と `key_buffer` を調整してください。

---

## 4. `max_allowed_packet` のサーバ／ダンプ間の整合

`[mysqldump]` 側だけ `max_allowed_packet = 32M` などで大きく、`[mysqld]` 側が `1M`〜`2M` のままになっていると、移行時のダンプ投入（リストア）で大きな `INSERT` 文が失敗します。

```ini
[mysqld]
max_allowed_packet = 32M

[mysqldump]
quick
max_allowed_packet = 32M
```

リストア用コマンドにも文字コード指定を揃えておくと、SJIS / EUC-JP ダンプの `0x5C`（`\`）誤認識を防げます：

```bash
/opt/mysql40/bin/mysql --default-character-set=sjis -u root -p <dbname> < dump.sql
```

---

## 5. InnoDB データ移行とバイナリログ管理

### InnoDB データの移行
- **物理ファイルコピーで移行する場合**: `innodb_data_file_path`（ファイル名・サイズ・`:autoextend` 指定）および `innodb_log_file_size` を旧環境と**完全一致**させる必要があります。不一致だと InnoDB 初期化エラーで起動しません。
- **論理ダンプ（`mysqldump`）から新規構築する場合**: `my.cnf` に指定した `innodb_data_home_dir`・`innodb_log_group_home_dir`・`innodb_log_arch_dir`・ログ出力先ディレクトリを事前に作成し、`chown -R mysql:mysql` してから起動してください。

### バイナリログ（`log-bin`）のローテーション
- MySQL 4.0 には `expire_logs_days` による自動削除機能がないため、`log-bin` を有効化している場合は、`PURGE MASTER LOGS BEFORE ...` などの定期削除ジョブ（cron 等）も新サーバへ漏れなく移行してください。

---

## 補足：PHP 8.4 (`php-fpm` + `mysql40.so`) 側の長期運用推奨設定

- `/etc/php-fpm.d/www.conf` で **`pm.max_requests = 500`**（または `1000`）を設定し、ワーカーを無停止ローテーションさせることで、大規模レガシーアプリ混在時でも長期間 RSS をフラットに保てます。
- SJIS ソースの PHP アプリを PHP 8.4 で稼働させる場合は、`/etc/php.d/99-php52-compat.ini` に以下をセットで設定してください（`internal_encoding` が未指定だと PHP 8.4 が既定の UTF-8 へ変換し、MySQL 4.0 の SJIS データと混在して文字化けします）：
  ```ini
  zend.multibyte = On
  zend.script_encoding = SJIS
  internal_encoding = SJIS
  default_charset = ""
  mysql.default_charset = sjis
  ```
