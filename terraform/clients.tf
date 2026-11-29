variable "portal_client_secret" {
  type      = string
  sensitive = true
}

# Hono がコールバックを受け取り、認可コードをトークンと交換する。
resource "keycloak_openid_client" "portal" {
  realm_id                   = keycloak_realm.practice.id
  client_id                  = "intranet-portal"
  name                       = "Intranet Portal"
  enabled                    = true
  access_type                = "CONFIDENTIAL"
  client_secret              = var.portal_client_secret
  standard_flow_enabled      = true
  pkce_code_challenge_method = "S256"

  valid_redirect_uris = ["http://localhost:3000/callback"]
}

resource "keycloak_openid_client_default_scopes" "portal" {
  realm_id  = keycloak_realm.practice.id
  client_id = keycloak_openid_client.portal.id

  # このリソースはデフォルトスコープ一覧全体を管理する。
  default_scopes = [
    "acr",
    "basic",
    "email",
    "profile",
    "roles",
    "web-origins",
    keycloak_openid_client_scope.employee_profile.name,
  ]
}
