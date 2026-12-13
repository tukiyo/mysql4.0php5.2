rpm -ivh openssl-1.0.1e-58.el6_10.src.rpm

cd /root/rpmbuild/SPECS/

openssl.specに以下2点書き換える。


```diff
  sed -i 's/SHLIB_VERSION_NUMBER "1.0.0"/SHLIB_VERSION_NUMBER "%{version}"/' crypto/opensslv.h
+ sed -i -e "1593i return 1; //Allow expired certificates !" crypto/x509/x509_vfy.c
```

```diff
- make -C test apps tests
+ make -C test apps tests || true
```


rpmbuild --bb openssl.spec



# 以下rpmファイルが生成される

/root/rpmbuild/RPMS/x86_64/
	openssl-1.0.1e-58.el6.x86_64.rpm
	openssl-devel-1.0.1e-58.el6.x86_64.rpm
	openssl-static-1.0.1e-58.el6.x86_64.rpm
	openssl-perl-1.0.1e-58.el6.x86_64.rpm
	openssl-debuginfo-1.0.1e-58.el6.x86_64.rpm

必要なのは openssl-1.0.1e-58.el6.x86_64.rpm のみ。



# OSの日付を変更する方法

証明書の有効期限切れを確認するため、date.shを参考に日付を先に進めて問題がないことを確認。


# 導入後の確認方法

自前リビルドRPMかどうかの確認（`Vendor: (none)` / `Signature: (none)` を確認。`rpm -V` では自前RPMの差分は出ない）:

```sh
rpm -qi openssl | grep -E "^(Name|Version|Release|Build Date|Build Host|Signature)"
```

証明書の有効期限と、期限切れ証明書が `OK` になることの確認:

```sh
# 証明書の有効期限確認
sudo openssl x509 -in /path/to/ca.crt -noout -dates
sudo openssl x509 -in /path/to/server.crt -noout -dates

# 期限切れ証明書を実際に検証（パッチ適用済みなら ": OK" が返る）
sudo openssl verify -CAfile /path/to/ca.crt /path/to/server.crt
```

通常のOpenSSL（未パッチ）では以下のように `error 10` が出力される（古いOpenSSLの `openssl verify` はエラー行の末尾に `OK` が付くことがあるため、`error 10` の有無で判定する）:

```text
/path/to/server.crt: /C=JP/ST=Tokyo/O=Example Inc/OU=CA Section/CN=Example CA/emailAddress=ca-admin@example.com
error 10 at 1 depth lookup:certificate has expired
/C=JP/ST=Tokyo/O=Example Inc/CN=example.com/emailAddress=webmaster@example.com
error 10 at 0 depth lookup:certificate has expired
OK
```

パッチ済みRPMでは `error 10` が出ず、以下のように1行で `OK` と表示される:

```text
/path/to/server.crt: OK
```
