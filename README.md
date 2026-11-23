# Keycloak IdP 練習環境

開発用コンテナ（app）、Keycloak、確認メールを受け取る Mailpit を起動します。
Docker関連ファイルを `docker/` にまとめています。

```text
docker/
├── compose.yml
├── app/Dockerfile
└── keycloak/Dockerfile
```

## 起動

ホスト側のリポジトリルートで実行してください。

```bash
docker compose -f docker/compose.yml up -d --build
```

Dev Containersの場合は、`.devcontainer.json` からリビルドしても起動します。
既存の外部ボリューム `codex-data` は引き続き使用します。新規環境で存在しない場合は、先に `docker volume create codex-data` を実行してください。

## 管理画面

- URL: http://localhost:8080/admin/
- 初期管理ユーザー: `admin`
- 初期管理パスワード: `admin`

ローカル学習用の `start-dev` と固定の初期認証情報を使用しています。ポートはホストのループバックにのみ公開します。本番環境には使用しないでください。

練習用の社内 IdP を構成するには、下の Terraform の手順を実行してください。

データは `keycloak-data` ボリュームに保存され、コンテナを再作成しても保持されます。初期管理ユーザーの環境変数は初回作成時に使用されます。作成後のパスワード変更は管理画面で行ってください。

appコンテナからの内部接続先は `http://keycloak:8080`、ホストのブラウザからは `http://localhost:8080` です。OIDCアプリを接続する際には、ブラウザとアプリの両方から到達できる共通の発行者URLを設定してください。

## Terraform

リポジトリルートから次のコマンドを実行すると、Terraform のバージョンを確認できます。

```bash
docker compose -f docker/compose.yml run --rm terraform version
```

Terraform はコマンドを実行するたびに起動し、実行後にコンテナを削除します。設定ファイル（`.tf`）はリポジトリの `terraform/` に置きます。このディレクトリをコンテナにマウントするため、設定ファイルやローカルの状態ファイルはホスト側に残ります。

`terraform/providers.tf` はプロバイダーの入手先とバージョンを指定し、Compose 内の `http://keycloak:8080` に接続します。認証には `master` Realm の管理者を使います。`realm.tf` に Realm とグループ、`clients.tf` に OIDC クライアントを定義しています。

- `group-sso`（表示名「グループ共通SSO」）は、グループ共通の社員アカウントを管理する Realm です。自己登録を無効にしています。
- `organizations.tf` は、同じ Realm に A社（`company-a`）と B社（`company-b`）を定義します。所属の管理は、管理画面の Organizations で各社の Members から行います。
- `employees` は社員をまとめるグループです。社員を作る場合は、管理画面の Users から追加し、このグループに所属させます。
- `intranet-portal` は Hono と htmx で作る社内ポータル向けの `CONFIDENTIAL` クライアントです。Hono が `http://localhost:3000/callback` で認可コードを受け取り、PKCE（S256）とクライアントシークレットを使ってトークンに交換する想定です。ブラウザの htmx リクエストは Hono 側のセッションを使います。

クライアントシークレットは Keycloak が生成します。管理画面の Clients → intranet-portal → Credentials で確認し、Hono サーバーの環境変数に設定します。Terraform の状態ファイルにもシークレットが記録されるため、状態ファイルは機密情報として扱います。

グループとクライアントは `keycloak_realm.practice.id` を参照するため、Terraform が先に Realm を作成します。

リポジトリルートで `init` を実行してプロバイダーを準備します。

```bash
docker compose -f docker/compose.yml run --rm terraform init
```

Keycloak を起動し、管理画面が開けるようになったら `plan` で変更内容を確認し、`apply` で反映します。以下の `admin` は練習環境の初期パスワードです。

```bash
docker compose -f docker/compose.yml up -d --build keycloak mailpit
docker compose -f docker/compose.yml run --rm -e KEYCLOAK_PASSWORD=admin terraform plan
docker compose -f docker/compose.yml run --rm -e KEYCLOAK_PASSWORD=admin terraform apply
```

`apply` の確認で `yes` と入力すると、管理画面の Realm 一覧に「グループ共通SSO」が表示されます。Realm を選ぶと、Organizations に A社と B社が表示されます。グループとクライアントは Groups と Clients で確認できます。

## A社・B社の初回ログインとパスキー登録

社員マスタから Keycloak に、ユーザー名、メールアドレス、社員属性を連携し、初回ログイン用のパスワードを手配します。パスキー登録は `group-sso` のデフォルト必須アクションなので、A社・B社を含む新規ユーザーに適用されます。

B社には初回のメール確認も求めます。連携処理で B社ユーザーを新規作成する際に、Keycloak Admin REST API のユーザー表現に次の項目を指定します。通常の属性同期では確認状態や完了済みの必須アクションを再設定しません。

```json
{
  "emailVerified": false,
  "requiredActions": ["VERIFY_EMAIL", "webauthn-register-passwordless"]
}
```

デフォルト必須アクションは新規ユーザー向けです。既存ユーザーにパスキー登録を求める場合は、管理画面の Users → 対象ユーザー → Required user actions で Webauthn Register Passwordless を追加します。B社でメール未確認の場合は Verify Email も追加します。

1. 初回は Keycloak のログイン画面でメールアドレスとパスワードを入力します。
2. B社のユーザーは、Keycloak から届く確認メールのリンクで確認を完了します。開発時の受信箱は `http://localhost:8025` です。初回ログインをそのまま続けるには、ログインを始めたブラウザでリンクを開いてください。
3. 画面に沿ってパスキーを登録します。次回以降はパスキーでログインでき、紛失時はパスワードでログインできます。

開発時は Keycloak のアクセス先を `http://localhost:8080` にそろえます。本番では固定の HTTPS ホスト名と送信用 SMTP を設定します。

## 社員情報を ID トークンから取得する

`user-profile.tf` で会社ID、社員ID、部署ID、等級IDを定義しています。社員本人は値を閲覧でき、更新は管理者が行います。

ユーザーと属性値は別アプリから連携する想定です。`company-id` には会社のエイリアス（例 `company-a`）を使います。Keycloak Organizations への所属も必要なら、組織のメンバーシップを別途設定します。

`client-scopes.tf` では、4項目を ID トークンに出すマッパーを `employee-profile` Client Scope にまとめています。`clients.tf` で `intranet-portal` のデフォルトスコープとして割り当てているので、Hono は `scope=openid` でログインを開始できます。コールバックで認可コードを交換し、受け取った ID トークンを OIDC ライブラリで検証してから、社員属性をセッションに取り込みます。

連携されたユーザーに4項目の値が設定されていると、ID トークンには `sub` などの標準クレームに加えて、次の値が含まれます。

```json
{
  "company-id": "company-a",
  "employee-id": "A-0001",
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
