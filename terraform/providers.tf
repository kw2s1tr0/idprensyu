terraform {
  required_providers {
    keycloak = {
      source  = "keycloak/keycloak"
      version = "5.8.0"
    }
  }
}

locals {
  keycloak_url = "http://keycloak:8080"
}

# Docker Compose 内では、サービス名 keycloak で管理 API に接続できる。
# 管理者パスワードは KEYCLOAK_PASSWORD 環境変数から読み込む。
provider "keycloak" {
  url       = local.keycloak_url
  client_id = "admin-cli"
  realm     = "master"
  username  = "admin"
}
