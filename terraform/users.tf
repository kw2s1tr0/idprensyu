resource "keycloak_user" "demo_employee" {
  realm_id = keycloak_realm.practice.id
  username = "demo-employee"
  email    = "demo-employee@example.test"

  attributes = {
    "company-id"    = "company-b"
    "employee-id"   = "B-0001"
    "department-id" = "sales"
    "grade-id"      = "G2"
  }

  depends_on = [keycloak_realm_user_profile.employees]
}

resource "terraform_data" "demo_employee_registration_email" {
  triggers_replace = keycloak_user.demo_employee.id

  provisioner "local-exec" {
    command = "/bin/sh \"${path.module}/send-passkey-registration.sh\""
    environment = {
      KEYCLOAK_URL   = local.keycloak_url
      KEYCLOAK_REALM = keycloak_realm.practice.realm
      KEYCLOAK_USER  = keycloak_user.demo_employee.id
    }
  }
}
