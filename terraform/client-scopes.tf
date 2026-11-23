resource "keycloak_openid_client_scope" "employee_profile" {
  realm_id    = keycloak_realm.practice.id
  name        = "employee-profile"
  description = "Employee attributes for the OIDC ID token"
}

resource "keycloak_openid_user_attribute_protocol_mapper" "employee_id_token" {
  for_each = local.employee_attributes

  realm_id                   = keycloak_realm.practice.id
  client_scope_id            = keycloak_openid_client_scope.employee_profile.id
  name                       = each.key
  user_attribute             = each.key
  claim_name                 = each.key
  claim_value_type           = "String"
  add_to_userinfo            = false
  add_to_id_token            = true
  add_to_access_token        = false
  add_to_token_introspection = false
}
