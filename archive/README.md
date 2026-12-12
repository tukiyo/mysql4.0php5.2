# Archive (旧構成・未 SecPatched 版・調査資料)

`secpatched/` 移行前の旧ディストリビューション構成、OpenSSL 1.1.1k ソース再ビルド検証版、および実験構成を退避したフォルダです。

- `Dockerfile/`
  - 旧 OS 向け: `centos5`, `centos8-*`, `debian10`, `ubuntu2004*`
  - 未 SecPatched 検証版: `ol8`, `almalinux9`（OpenSSL 1.1.1k パッチ版）, `ubuntu2604`, `ubuntu2604-openssl3`（調査中止）
- `files.*/`: 上記各 Dockerfile 専用の補助ファイル群
- `docs/`: 調査ノウハウ HTML（`rocky10_build_knowhow.html`, `ubuntu2604_build_knowhow.html`）

※ 従来から利用している **CentOS 6 / CentOS 7** 構成はリポジトリルート直下の `Dockerfile/centos6*`, `Dockerfile/centos7*`, `files.centos6/`, `files.centos7/` にそのまま残しています。
