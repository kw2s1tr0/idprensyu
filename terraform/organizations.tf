resource "keycloak_organization" "company_a" {
  realm   = keycloak_realm.practice.realm
  name    = "A社"
  alias   = "company-a"
  enabled = true
}

resource "keycloak_organization" "company_b" {
  realm   = keycloak_realm.practice.realm
  name    = "B社"
  alias   = "company-b"
  enabled = true
}
