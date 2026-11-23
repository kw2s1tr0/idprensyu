# 社員アカウントを管理する Realm。アカウントは管理者が発行する。
resource "keycloak_realm" "practice" {
  realm                    = "group-sso"
  display_name             = "グループ共通SSO"
  enabled                  = true
  registration_allowed     = false
  organizations_enabled    = true
  login_with_email_allowed = true
  verify_email             = false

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

resource "keycloak_required_action" "register_passkey" {
  realm_id       = keycloak_realm.practice.id
  alias          = "webauthn-register-passwordless"
  name           = "Webauthn Register Passwordless"
  enabled        = true
  default_action = true
  priority       = 90
}

resource "keycloak_group" "employees" {
  realm_id = keycloak_realm.practice.id
  name     = "employees"
}
