# Alpine Linux 3.25 All-in-One LAMP コンテナサンプル（Apache 2.2 + PHP 5.2 + MySQL 4.0 + Postfix + cron + logrotate + sshd）

レガシー LAMP（旧 CentOS 5 / 6 の単一サーバ構成）をそのまま **Alpine Linux 3.25 (`x86_64`) コンテナ 1 台** にまとめて動かすための実用サンプルです。

> [!NOTE]
> 1 コンテナ 1 プロセス原則からは外れる「単一コンテナ内オールインワン構成」ですが、レガシー単一サーバからの短期リフト＆シフト用途で実運用上の事故（ゾンビプロセス・`docker stop` 時の MySQL 破損・ログ肥大化）を防ぐため、以下の対策を組み込んでいます。
> - **`supervisord` を PID 1** に配置し、`mysqld` → `postfix` → `httpd22` → `crond` → `sshd` の起動順制御・自動再起動・ゾンビ回収を担当。
> - **`mysqld` に `stopsignal=TERM` + `stopwaitsecs=30`**（`docker-compose.yml` 側も `stop_grace_period: 35s`）を設定し、`docker stop` 時に MySQL 4.0 を安全にシャットダウン。
> - **`crond` + `logrotate`** で Apache / MySQL / PHP / cron ログを自動ローテーション（Apache は `httpd -k graceful`、MySQL / PHP / cron は `copytruncate`）。
> - **`sshd` + UID `1000` 一般ユーザー + root 専用編集権限**: `PermitRootLogin no` で root 直接 SSH を禁止し、一般ユーザー（`appuser`, UID/GID `1000`）でログイン。設定ファイル・Web ファイルは `root:root`（`0755`/`0644`）で保護しているため、**閲覧は可能・編集は `sudo` または `su -` で root にならないと不可**。
> - **`opt-openssl-allow-expired` の隔離適用**: `ALLOW_EXPIRED_CERTS=1` 時も `opt-httpd22` プロセスのみへ `LD_LIBRARY_PATH` / `OPENSSL_CONF` を渡し、OS の `sshd` / `apk` / `curl` / `cron` へは影響させない設計。

## 同梱コンポーネント

| コンポーネント | 内容 | 管理方法 |
| :--- | :--- | :--- |
| **Apache HTTP Server 2.2.34-SecPatched** | `/opt/httpd22/`（EOL 後 CVE 01〜12 適用済み、`Order allow,deny` / `SSLRequire` そのまま動作） | `supervisord`（`httpd22`） |
| **PHP 5.2.17-SecPatched** | non-ZTS（`no-debug-non-zts-20060613`）+ `PEAR::DB` + `mysql` / `pdo_mysql` / `gd` / `mcrypt` / `mhash` | Apache `mod_php5` + CLI |
| **MySQL 4.0.30-Y2106-local** | `/opt/mysql40/`（初回起動時に `/var/lib/mysql` を自動初期化、SJIS 既定・2106 年対応） | `supervisord`（`mysqld`） |
| **隔離 OpenSSL 3.5.x** | `/opt/openssl-allow-expired/`（期限切れ・SHA-1・TLS 1.0 証明書を `opt-httpd22` のみで許可） | `ALLOW_EXPIRED_CERTS=1\|0` |
| **cron** | BusyBox `crond`（`/etc/crontabs/root`：日次 `logrotate`＋PHP 5.2 バッチサンプル） | `supervisord`（`crond`） |
| **logrotate** | `/etc/logrotate.d/lamp`（`/var/log/httpd/*_log`・`/var/log/mysql/mysqld.err`・`/var/log/php_errors.log`・`/var/log/cron.log`） | `crond` から毎日 04:00 実行 |
| **タイムゾーン・ロケール** | `TZ=Asia/Tokyo`（JST）・`LANG=ja_JP.UTF-8` / `LC_ALL=ja_JP.UTF-8`（`tzdata` + `musl-locales` + `/etc/profile.d/99-ja-jst.sh` + `/etc/bash/bashrc`） | OS / SSH / PHP / MySQL / cron 共通 |
| **Postfix（SMTP リレー転送専用）** | `inet_interfaces = loopback-only`、`SMTP_RELAYHOST`（任意で SASL 認証 + TLS）で外部 SMTP サーバへ転送。PHP `mail()` / `mutt` / `cron` から送信可能。 | `supervisord`（`postfix`） |
| **sshd + UID 1000 一般ユーザー** | OpenSSH (`PermitRootLogin no`, `internal-sftp`, `-E /var/log/sshd/sshd.log`) + `appuser` (UID/GID `1000`, `wheel`) + `sudo` | `supervisord`（`sshd`） |
| **運用 CLI ツール** | `screen`, `git`, `tig`, `rsync`, `mutt`, `nkf`（2.1.5 をマルチステージビルドで同梱） | コンテナ内シェル |
| **ホスト名指定** | `docker-compose.yml` の `hostname: ${CONTAINER_HOSTNAME:-dev01.local}` を `/etc/hosts`・Apache `ServerName`・Postfix `myhostname` へ自動反映 | `CONTAINER_HOSTNAME=www01.local` 等 |

## ディレクトリ構成

```text
examples/alpine-lamp-allinone/
├── Dockerfile                # Alpine 3.25 x86_64 オールインワン LAMP イメージ定義
├── docker-compose.yml        # 永続ボリューム・graceful stop・ヘルスチェック付き構成例
├── entrypoint.sh             # 初回 MySQL 初期化・ALLOW_EXPIRED_CERTS ラッパー生成・httpd -t 検証
├── supervisord.conf          # PID 1 プロセス管理（mysqld / httpd22 / crond）
├── conf/
│   ├── httpd.conf            # Apache 2.2 本体設定（prefork / mod_php5 / mod_ssl）
│   ├── conf.d/00-local.conf  # 追加 VirtualHost・mTLS/SSLRequire テンプレート
│   ├── my.cnf                # MySQL 4.0 設定（SJIS・thread_cache=64）
│   ├── php.ini               # PHP 5.2 本体設定
│   ├── php.d/custom.ini      # 拡張モジュール・MySQL ソケット設定
│   ├── logrotate-lamp        # /etc/logrotate.d/lamp（httpd / mysql / php / cron / sshd / postfix）
│   ├── crontab-root          # /etc/crontabs/root（logrotate + PHP CLI バッチ）
│   ├── sshd_config           # /etc/ssh/sshd_config（PermitRootLogin no / internal-sftp / host_keys 分離）
│   └── postfix-main.cf       # /etc/postfix/main.cf（SMTP リレー転送専用 null-client）
└── app/
    ├── index.php             # Apache 2.2 + PHP 5.2 + PEAR::DB + MySQL 4.0 動作確認ページ
    └── sample_batch.php      # cron 実行用 PHP 5.2 CLI バッチサンプル
```

## 前提条件

リポジトリルートに以下のビルド済み APK ディレクトリが存在すること（未作成の場合は [`../../secpatched/alpine/README.md`](../../secpatched/alpine/README.md) および [`../../secpatched/alpine-httpd22/README.md`](../../secpatched/alpine-httpd22/README.md) に従って生成してください）。

- `apk.alpine3.25.x86_64/`
- `apk.alpine3.25-httpd22.x86_64/`

## クイックスタート（ホスト側ディレクトリ bind mount）

```bash
# 1. ホスト側マウント用ディレクトリを作成して起動（ホスト名や SMTP リレーを環境変数で指定可能）
cd examples/alpine-lamp-allinone
mkdir -p ./data/{mysql,www,cron,ssh-host-keys} ./logs/{httpd,mysql,sshd,mail}
CONTAINER_HOSTNAME=www01.local SMTP_RELAYHOST="[smtp.example.com]:587" docker compose up -d --build

# 2. 動作確認（Host / JST / Apache 2.2 + PHP 5.2 + PEAR::DB + MySQL 4.0 Y2106）
curl -i http://127.0.0.1:8080/

# 3. 常駐プロセス状態確認
docker exec alpine-lamp-allinone supervisorctl status

# 4. logrotate の手動ドライラン / 強制実行テスト
docker exec alpine-lamp-allinone logrotate -d /etc/logrotate.conf
docker exec alpine-lamp-allinone logrotate -f -v /etc/logrotate.conf

# 5. PHP 5.2 CLI バッチ（cron 対象）の手動実行テスト
docker exec alpine-lamp-allinone /usr/local/php/bin/php /var/www/cron/sample_batch.php

# 6. Apache のみ再読み込み（設定変更後）
docker exec alpine-lamp-allinone /opt/httpd22/bin/httpd -t
docker exec alpine-lamp-allinone /opt/httpd22/bin/httpd -k graceful

# 7. SSH ログイン & 権限確認（一般ユーザー UID 1000 → sudo / su - で root 昇格）
ssh -p 2222 appuser@127.0.0.1
# ログイン後:
#   id                                         # uid=1000(appuser) gid=1000(appuser) groups=10(wheel),1000(appuser)
#   cat /var/www/html/index.php                # 閲覧 OK
#   touch /var/www/html/test.txt               # Permission denied（root 以外は編集不可）
#   sudo touch /var/www/html/test.txt          # sudo で root 昇格すれば編集 OK
#   su -                                       # root へ切替も可能

# 8. 安全に停止（supervisord が mysqld を SIGTERM で正常終了させる）
docker compose down
```

### ホスト側で `iptables` + `ipset` を使う場合の設計と注意点

ホスト側で `iptables` / `ipset` を運用する場合、**コンテナ側へ `NET_ADMIN` 権限や `iptables` パッケージを追加する必要はありません**（コンテナ権限を広げない方が安全です）。代わりに、**ネットワーク方式によってホスト側でルールを入れるチェーンが異なる**点に注意してください。

#### 方式 A: 標準 bridge ネットワーク（`ports: "8080:80"` 等）を使う場合 → `DOCKER-USER` チェーン
Docker の公開ポートは NAT (`PREROUTING` → `FORWARD`) を通るため、**ホストの `INPUT` チェーンに書いたルールは素通りします**。必ず **`DOCKER-USER` チェーン** へルールを挿入してください。

```bash
# 例: ipset でブロックリストを作成し、コンテナ宛通信を DOCKER-USER で遮断
ipset create blocklist hash:net -exist
ipset add blocklist 203.0.113.0/24 -exist
iptables -I DOCKER-USER -i eth0 -m set --match-set blocklist src -j DROP

# 例: 特定ポート（例: SSH 2222）を許可リストのみ通過させる場合
ipset create admin_allow hash:net -exist
ipset add admin_allow 198.51.100.10/32 -exist
iptables -I DOCKER-USER -i eth0 -p tcp --dport 22 -m set ! --match-set admin_allow src -j DROP
```
※ `DOCKER-USER` で判定される宛先ポートは DNAT 後の **コンテナ側ポート**（例: `80` / `22`）になる点に注意してください。また、`docker-proxy` によるアクセスログの送信元 IP 書き換わりを避けたい場合は、ホストの `/etc/docker/daemon.json` に `"userland-proxy": false` を設定するか、下の **方式 B** を使用してください。

#### 方式 B: `network_mode: host` を使う場合（既存 `INPUT` チェーンをそのまま流用したい場合に推奨）
レガシー単一サーバと同じく **ホストの `INPUT` チェーンに書いてある既存の `iptables` + `ipset` ルールをそのまま使いたい場合** や、Apache のアクセスログ・`Order allow,deny` へ確実に実クライアント IP を渡したい場合は、[`docker-compose.yml`](docker-compose.yml) で以下を切り替えるだけで対応できます。

1. `ports:` をコメントアウトし、`network_mode: host` を有効化。
2. ホスト側 `sshd`（22 番）と衝突しないよう、環境変数 **`SSH_PORT: "2222"`** を指定（`entrypoint.sh` がコンテナ内 `/etc/ssh/sshd_config` の `Port` を自動変更）。
3. ホスト側 `httpd` / `mysqld` が停止していれば、コンテナの Apache (80/443)・MySQL (127.0.0.1:3306)・sshd (2222) がそのまま待ち受け、ホストの `INPUT` チェーンの `iptables` / `ipset` がそのまま効きます。

### ホスト側での `fail2ban` 連携（ホスト側配置を推奨）

`fail2ban` は **`iptables` / `ipset` を管理するホスト側へ導入** し、bind mount したログディレクトリ（`./logs/httpd/*_log`・`./logs/sshd/sshd.log`）を直接監視する構成が最も安全です（コンテナ側へ `NET_ADMIN` 権限を渡す必要がありません）。

```ini
# ホスト側 /etc/fail2ban/jail.d/alpine-lamp.local の例
[alpine-lamp-sshd]
enabled  = true
filter   = sshd
logpath  = /path/to/examples/alpine-lamp-allinone/logs/sshd/sshd.log
port     = 22
# bridge 方式は DOCKER-USER、network_mode: host 方式は INPUT を指定
chain    = DOCKER-USER
banaction = iptables-ipset-proto6
maxretry = 5
bantime  = 1h

[alpine-lamp-httpd-auth]
enabled  = true
filter   = apache-auth
logpath  = /path/to/examples/alpine-lamp-allinone/logs/httpd/error_log
port     = http,https
chain    = DOCKER-USER
banaction = iptables-ipset-proto6
maxretry = 5
bantime  = 1h
```

### ホスト側ディレクトリ bind mount と権限運用の注意点
- **初回自動初期化**: `./data/mysql`・`./data/www`・`./data/cron`・`./data/ssh-host-keys` が空でも、初回起動時に `entrypoint.sh` が MySQL 4.0 DB・サンプル PHP・OpenSSH ホスト鍵（`/etc/ssh/host_keys/` へ分離配置しているため `/etc/ssh/sshd_config` を上書きしません）を自動生成します。既存ファイルがある場合は上書きしません。
- **「root 以外は編集不可」の維持**: 環境変数 `ENFORCE_ROOT_OWNERSHIP=1`（既定）により、起動時に `/var/www/html` と `/var/www/cron` を **`root:root`（ディレクトリ `0755` / ファイル `0644`）** へ揃えます。UID `1000` の一般ユーザー（`appuser`）は閲覧のみ可能で、変更には必ず `sudo` または `su -` が必要です（アプリが Web から書き込むディレクトリ等があり起動時 `chown` を無効にしたい場合は `ENFORCE_ROOT_OWNERSHIP=0` にし、ホスト側で手動権限設定してください）。
- **本番運用時の SSH セキュリティ**: `docker-compose.yml` のサンプルパスワード（`SSH_PASSWORD` / `ROOT_PASSWORD`）は必ず変更し、可能な限り `SSH_AUTHORIZED_KEY` + `SSH_DISABLE_PASSWORD_AUTH=1`（公開鍵認証専用）で運用してください。
- **Apple Silicon Mac（Rosetta 2）で `linux/amd64` イメージへ SSH テストする場合の注意**: OpenSSH は Linux の seccomp-bpf を使用するため、Rosetta 2（`arm64` カーネル上で `x86_64` バイナリ実行）環境では接続時に `prctl(PR_SET_SECCOMP): Invalid argument` で切断される場合があります。ネイティブ `x86_64` Linux サーバまたは QEMU `x86_64` VM（`colima-c6qemu` 等）上では正常に SSH ログインできます。

### OS 標準の Apache 2.4 版にしたい場合
本サンプルの `Dockerfile` で `opt-httpd22-*.apk` / `local-php-httpd22-*.apk` の代わりに Alpine 公式 `apache2` + `apache2-ssl` と `apk.alpine3.25.x86_64/local-php-*.apk` を使えば、同じ `supervisord` + `crond` + `logrotate` 構成をそのまま Apache 2.4 版へ切り替えられます。
