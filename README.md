# Keycloak IdP 練習環境

開発用コンテナ（app）、Keycloak、PostgreSQL、確認メールを受け取る Mailpit を起動します。PostgreSQL が接続を受け付けるようになってから Keycloak が起動し、Keycloak の準備ができると Terraform が社内 IdP の設定を反映します。
Docker関連ファイルを `docker/` にまとめています。

```text
docker/
├── compose.yml
├── app/Dockerfile
├── keycloak/Dockerfile
└── terraform/Dockerfile
```

## 起動

ホスト側のリポジトリルートで実行してください。

```bash
docker compose -f docker/compose.yml up -d --build
```

Dev Containersの場合は、`.devcontainer.json` からリビルドしても起動し、同じように Terraform が実行されます。
既存の外部ボリューム `codex-data` は引き続き使用します。新規環境で存在しない場合は、先に `docker volume create codex-data` を実行してください。

## 管理画面

- URL: http://localhost:8080/admin/
- 初期管理ユーザー: `admin`
- 初期管理パスワード: `admin`

ローカル学習用の `start-dev` と固定の初期認証情報を使用しています。ポートはホストのループバックにのみ公開します。本番環境には使用しないでください。

Realm、ユーザー、パスキーなどは PostgreSQL の `keycloak-postgres-data` ボリュームに保存されます。DB は Compose の内部ネットワークから接続します。開発用のDBパスワードは `keycloak` で、新規のDBを作成する前に `KEYCLOAK_DB_PASSWORD` で変更できます。

以前の H2 データは旧 `keycloak-data` ボリュームに残ります。PostgreSQL は空のDBから始まるため、Realm やテストユーザーは Terraform が作り直し、H2 に登録済みのパスキーは引き継がれません。

初期管理ユーザーの環境変数は初回作成時に使用されます。管理画面でパスワードを変更した場合は、次回から Compose に `KEYCLOAK_PASSWORD` 環境変数で変更後の値を渡してください。

appコンテナからの内部接続先は `http://keycloak:8080`、ホストのブラウザからは `http://localhost:8080` です。OIDCアプリを接続する際には、ブラウザとアプリの両方から到達できる共通の発行者URLを設定してください。

## Terraform

起動時の `terraform` サービスは、Keycloak と Mailpit の準備完了を待って `terraform init` と `terraform apply -auto-approve` を実行し、終了します。完了は次のコマンドで確認できます。

```bash
docker compose -f docker/compose.yml logs terraform
```

設定とローカルの状態ファイルは、コンテナにマウントしているホスト側の `terraform/` に残ります。初回の `init` でプロバイダーのロックファイルも生成されます。

`terraform/providers.tf` はプロバイダーの入手先とバージョンを指定し、Compose 内の `http://keycloak:8080` に接続します。認証には `master` Realm の管理者を使います。`realm.tf` に Realm、`clients.tf` に OIDC クライアントを定義しています。

- `group-sso`（表示名「グループ共通SSO」）は、グループ共通の社員アカウントを管理する Realm です。自己登録を無効にしています。
- `users.tf` は、登録メールと社員属性の確認に使うテストユーザーを1人作成します。
- `intranet-portal` は Hono と htmx で作る社内ポータル向けの `CONFIDENTIAL` クライアントです。Hono が `http://localhost:3000/callback` で認可コードを受け取り、PKCE（S256）とクライアントシークレットを使ってトークンに交換する想定です。ブラウザの htmx リクエストは Hono 側のセッションを使います。

クライアントシークレットは Keycloak が生成します。管理画面の Clients → intranet-portal → Credentials で確認し、Hono サーバーの環境変数に設定します。Terraform の状態ファイルにもシークレットが記録されるため、状態ファイルは機密情報として扱います。

設定を再適用する場合は、`terraform` サービスを起動します。

```bash
docker compose -f docker/compose.yml up -d terraform
```

反映後、管理画面で「グループ共通SSO」を選び、Users でテストユーザー、Clients でポータルの設定を確認できます。

## パスキーの初回登録

開発用のテストユーザーは `demo-employee`、メールアドレスは `demo-employee@example.test` です。社員属性を設定してあり、初期パスワードの発行は不要です。実際の社員は、社員マスタから Keycloak にユーザー名、登録済みメールアドレス、社員属性を連携する想定です。

1. 環境構築時に、Terraform がテストユーザーの登録メールを送るよう Keycloak に依頼します。開発時の受信箱は `http://localhost:8025` です。通常の再起動や再適用では同じメールを再送しません。期限切れなどで再送する場合は、管理画面の **Users → demo-employee → Credentials → Credential Reset** で **Webauthn Register Passwordless** を指定します。
2. 社員がメールのリンクを開き、パスキーを登録します。スマホで開いた場合は、そのスマホで指紋・顔認証・PIN などを使って承認します。PC で開いた場合も、対応するブラウザとOSなら「別のデバイスを使う」を選び、PC に出る QR をスマホで読み取って登録できます。
3. 登録が済んだら社内ポータルを開き、パスキーでログインします。使えるパスキーをすべて失った場合は、管理者が本人確認して登録メールを再発行します。

対象者にまとめて送る運用では、管理側の処理が社員ごとに `PUT /admin/realms/group-sso/users/{userId}/execute-actions-email` を呼びます。リクエスト本文は `["webauthn-register-passwordless"]` です。

Terraform はパスキーのポリシーと開発用 SMTP を設定します。パスキー登録には、登録メールの送信時に指定する Keycloak 標準のアクションを使います。社員の連携と登録メールの一括送信は管理側の処理で行います。

メールに載る Keycloak の URL は、既定で `http://localhost:8080` です。スマホでメールのリンクを直接開く場合は、スマホから到達できる Keycloak の HTTPS URL を `KEYCLOAK_PUBLIC_URL` で指定します。

## 社員情報を ID トークンから取得する

`user-profile.tf` で会社ID、社員ID、部署ID、等級IDを定義しています。社員本人は値を閲覧でき、更新は管理者が行います。

実際の社員と属性値は別アプリから連携する想定です。`company-id` には社員マスタ上の会社IDを設定します。

`client-scopes.tf` では、4項目を ID トークンに出すマッパーを `employee-profile` Client Scope にまとめています。`clients.tf` で `intranet-portal` のデフォルトスコープとして割り当てているので、Hono は `scope=openid` でログインを開始できます。コールバックで認可コードを交換し、受け取った ID トークンを OIDC ライブラリで検証してから、社員属性をセッションに取り込みます。

連携されたユーザーに4項目の値が設定されていると、ID トークンには `sub` などの標準クレームに加えて、次の値が含まれます。

```json
{
  "company-id": "company-b",
  "employee-id": "B-0001",
  "department-id": "sales",
  "grade-id": "G2"
}
```

## ログと停止

ホスト側のリポジトリルートで実行します。

```bash
docker compose -f docker/compose.yml logs -f keycloak
docker compose -f docker/compose.yml down
```

`down` ではデータボリュームは削除されません。

公式手順: https://www.keycloak.org/getting-started/getting-started-docker
