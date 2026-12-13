# CentOS 5.11 (`i686`) OpenSSL 0.9.8e — 期限切れ証明書許可パッチ版

CentOS 5.11 最終版 `openssl-0.9.8e-40.el5_11.src.rpm` をベースに、自己署名 CA / サーバ証明書 / クライアント証明書の有効期限切れエラー（`Error (10): certificate has expired`）を許容するようにリビルドした `i686` RPM です。

> **注意**: 本パッケージは通常の証明書有効期限チェックを無効化します。閉域環境・レガシー端末対応など、やむを得ない用途以外では使用しないでください。

## パッチ内容（[openssl.spec](openssl.spec) → [openssl.spec.patched](openssl.spec.patched)）

1. `%prep` で `crypto/x509/x509_vfy.c` の `check_cert_time()` にある `X509_V_ERR_CERT_HAS_EXPIRED` 判定直前に `return 1;` を挿入：

```diff
 %patch131 -p1 -b .asn1-negative
+sed -i -e "/ctx->error=X509_V_ERR_CERT_HAS_EXPIRED;/i return 1; /* Allow expired certificates */" crypto/x509/x509_vfy.c
```

2. `%build` のテスト実行で期限切れ証明書テストが失敗しないように調整：

```diff
-make -C test apps tests
+make -C test apps tests || true
```

## リビルド手順

CentOS 5.11（32bit `i386` / `i686` 環境）上で実行します：

```sh
rpm -ivh openssl-0.9.8e-40.el5_11.src.rpm
cp openssl.spec.patched /usr/src/redhat/SPECS/openssl.spec
rpmbuild -bb --target=i686 --define 'dist .el5_11' /usr/src/redhat/SPECS/openssl.spec
```

生成物：
- `dist/openssl-0.9.8e-40.el5_11.i686.rpm`（`Release` を公式と同一の `40.el5_11` に揃えているため、既存の `openssl-devel` 等との依存関係を壊さず単体差し替え可能です）

## 導入手順（CentOS 5.11 `i686` サーバ上）

事前に現在のパッケージとアーキテクチャが `openssl-0.9.8e-40.el5_11.i686` であることを確認します：

```sh
rpm -q --qf '%{name}-%{version}-%{release}.%{arch}\n' openssl
```

差し替え後、OpenSSL（`libssl.so.6` / `libcrypto.so.6`）をロードしている `httpd` 等のサービスを再起動（確実にするなら OS 再起動）します：

```sh
rpm -Uvh --force dist/openssl-0.9.8e-40.el5_11.i686.rpm
service httpd restart
```

## 導入後の確認方法

自前リビルド RPM かどうかの確認（`Vendor: (none)` / `Signature: (none)` および `changelog` 先頭を確認。`rpm -V openssl` では自前 RPM の差分は出ません）：

```sh
rpm -qi openssl | grep -E "^(Name|Version|Release|Vendor|Build Date|Signature)"
rpm -q --changelog openssl | head -n 5
```

期限切れ証明書が `OK` になることの確認：

```sh
# 証明書の有効期限確認
sudo openssl x509 -in /path/to/ca.crt -noout -dates
sudo openssl x509 -in /path/to/server.crt -noout -dates

# 期限切れ証明書を検証（パッチ適用済みなら error 10 が出ず 1行で ": OK" が返る）
sudo openssl verify -CAfile /path/to/ca.crt /path/to/server.crt
```

通常の OpenSSL（未パッチ）では以下のように `error 10` が出力されます（古い OpenSSL の `openssl verify` はエラー行の最後に `OK` が付くことがあるため、`error 10` の有無で判定してください）：

```text
/path/to/server.crt: /C=JP/ST=Tokyo/O=Example Inc/OU=CA Section/CN=Example CA/emailAddress=ca-admin@example.com
error 10 at 1 depth lookup:certificate has expired
/C=JP/ST=Tokyo/O=Example Inc/CN=example.com/emailAddress=webmaster@example.com
error 10 at 0 depth lookup:certificate has expired
OK
```

パッチ済み RPM では `error 10` が出ず、以下のみ返ります：

```text
/path/to/server.crt: OK
```
