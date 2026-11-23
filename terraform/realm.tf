# 社員アカウントを管理する Realm。アカウントは管理者が発行する。
resource "keycloak_realm" "practice" {
  realm                = "group-sso"
  display_name         = "グループ共通SSO"
  enabled              = true
  registration_allowed = false

  web_authn_passwordless_policy {
    passwordless_passkeys_enabled = true
    relying_party_entity_name     = "グループ共通SSO"
    require_resident_key          = "Yes"
    user_verification_requirement = "required"
  }

  smtp_server {
    host = "mailpit"
    port = 1025
    from = "no-reply@example.test"
  }
}
