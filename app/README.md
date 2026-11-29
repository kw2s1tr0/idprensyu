# 社内ポータル

Docker ホスト側で Compose の変更を反映すると、開発用クライアントシークレットが `app` コンテナに渡り、Terraform が同じ値を Keycloak に設定します。Terraform の適用が完了したら、Dev Container の `/app/app` で次を実行します。

```bash
pnpm install --frozen-lockfile
pnpm dev
```

ホストのブラウザで `http://localhost:3000/` を開いてログインすると、コールバック画面に社員 ID が表示されます。
