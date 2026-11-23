# 開発環境

- このワークスペースの `/app` は、Docker Compose の `app` サービスとして起動した Dev Container 内のリポジトリです。
- Docker Compose の起動・停止や Dev Container のリビルドは、ユーザーが Docker ホスト側で行います。このコンテナ内で実行できる前提で進めないでください。
- Compose や Dockerfile を変更したら、コンテナ内で実施した検証と、ホスト側での起動・リビルドの確認を分けて報告してください。
