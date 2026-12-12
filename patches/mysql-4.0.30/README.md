# MySQL 4.0.30 Patches

任意のディストリビューションで `mysql-4.0.30.tar.gz` をビルドする際に使用するパッチ群です。

## パッチ一覧

| ファイル | strip | 用途 | 概要 |
| :--- | :--- | :--- | :--- |
| `mysql-4.0.30-y2106-uint32-timestamp.patch` | `-p1 --fuzz=0` | **推奨（Y2038/Y2106 対策）** | `TIMESTAMP`（`timestamp(14)` 含む）・`UNIX_TIMESTAMP()`・`FROM_UNIXTIME()`・`DATE_FORMAT()`/`YEAR()` を符号なし 32-bit 上限（`2106-02-07 06:28:15 UTC` / `15:28:15 JST`）まで拡張。2070–2106 年の 4 桁西暦表示バグも修正。ディスク上 4 バイト形式およびインデックス形式は既存と 100% 互換（`REPAIR TABLE` 不要）。 |
| `optional/gen_lex_hash.cc.patch` | `-p0` | 任意（一部旧 GCC 環境向け） | `sql/gen_lex_hash.cc` で重複シンボル終了を回避するレガシーパッチ（AlmaLinux 9/10 の GCC では通常不要）。 |

## 自動適用スクリプト（`apply.sh`）の使い方

```bash
# 標準適用（Y2106 パッチのみ）
./apply.sh --src /path/to/mysql-4.0.30

# 古い環境で gen_lex_hash.cc.patch も必要な場合
./apply.sh --src /path/to/mysql-4.0.30 --with-gen-lex-hash

# 事前テスト（ソースを変更しない）
./apply.sh --src /path/to/mysql-4.0.30 --dry-run
```
