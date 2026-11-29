# Keycloak IdP 練習環境

開発用コンテナ（app）、Keycloak、PostgreSQL を起動します。PostgreSQL が接続を受け付けるようになってから Keycloak が起動し、Keycloak の準備ができると Terraform が社内 IdP の設定を反映します。
Docker関連ファイルを `docker/` にまとめています。

```text
docker/
├── compose.yml
└── app/Dockerfile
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

Realm やユーザーなどは PostgreSQL の `keycloak-postgres-data` ボリュームに保存されます。DB は Compose の内部ネットワークから接続します。開発用のDBパスワードは `keycloak` で、新規のDBを作成する前に `KEYCLOAK_DB_PASSWORD` で変更できます。

以前の H2 データは旧 `keycloak-data` ボリュームに残ります。PostgreSQL は空のDBから始まるため、Realm やテストユーザーは Terraform が作り直し。

初期管理ユーザーの環境変数は初回作成時に使用されます。管理画面でパスワードを変更した場合は、次回から Compose に `KEYCLOAK_PASSWORD` 環境変数で変更後の値を渡してください。

appコンテナからの内部接続先は `http://keycloak:8080`、ホストのブラウザからは `http://localhost:8080` です。OIDCアプリを接続する際には、ブラウザとアプリの両方から到達できる共通の発行者URLを設定してください。

## Terraform

起動時の `terraform` サービスは、Keycloak の準備完了を待って `terraform init` と `terraform apply -auto-approve` を実行し、終了します。完了は次のコマンドで確認できます。

```bash
docker compose -f docker/compose.yml logs terraform
```

設定とローカルの状態ファイルは、コンテナにマウントしているホスト側の `terraform/` に残ります。初回の `init` でプロバイダーのロックファイルも生成されます。

`terraform/providers.tf` はプロバイダーの入手先とバージョンを指定し、Compose 内の `http://keycloak:8080` に接続します。認証には `master` Realm の管理者を使います。`realm.tf` に Realm、`clients.tf` に OIDC クライアントを定義しています。

- `group-sso`（表示名「グループ共通SSO」）は、グループ共通の社員アカウントを管理する Realm です。自己登録を無効にしています。
- `users.tf` は、ログインと社員属性の確認に使うテストユーザーを1人作成します。
- `intranet-portal` は Hono と htmx で作る社内ポータル向けの `CONFIDENTIAL` クライアントです。Hono が `http://localhost:3000/callback` で認可コードを受け取り、PKCE（S256）とクライアントシークレットを使ってトークンに交換する想定です。ブラウザの htmx リクエストは Hono 側のセッションを使います。

Compose は開発用のクライアントシークレットを Hono と Terraform に渡します。Terraform の適用時に、同じ値が Keycloak の `intranet-portal` クライアントに設定されます。値を変更する場合は、Docker ホスト側で `KEYCLOAK_CLIENT_SECRET` を指定して Compose を起動してください。Terraform の状態ファイルにもシークレットが記録されます。

設定を再適用する場合は、`terraform` サービスを起動します。

```bash
docker compose -f docker/compose.yml up -d terraform
```

反映後、管理画面で「グループ共通SSO」を選び、Users でテストユーザー、Clients でポータルの設定を確認できます。

## テストユーザーでログイン

`group-sso` Realm の開発用アカウントです。社内ポータルから Keycloak のログイン画面を開き、次の認証情報を入力します。

- ユーザー名 `demo-employee`
- 初期パスワード `demo-employee`
- 登録メールアドレス `demo-employee@example.test`

初回ログイン時のパスワード変更は不要です。実際の社員は、社員マスタから Keycloak にユーザー名、登録済みメールアドレス、社員属性を連携する想定です。

Terraform が初期パスワードを設定するのはユーザー作成時です。以前の構成で作成済みの `demo-employee` には、管理画面で `group-sso` を選び、**Users → demo-employee → Credentials → Set password** から同じパスワードを設定してください。**Temporary** はオフにします。

## パスキーを任意で登録する

1. [Keycloak のアカウント画面](http://localhost:8080/realms/group-sso/account/) にパスワードでログインします。
2. **Account security → Signing in** を開き、**Passwordless** の **Passkey** を設定します。

登録後はパスキーでもログインできます。未登録の場合や端末を紛失した場合は、引き続きパスワードでログインできます。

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
