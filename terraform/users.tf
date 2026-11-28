resource "keycloak_user" "demo_employee" {
  realm_id = keycloak_realm.practice.id
  username = "demo-employee"
  email    = "demo-employee@example.test"

  initial_password {
    value     = "demo-employee"
    temporary = false
  }

  attributes = {
    "company-id"    = "company-b"
    "employee-id"   = "B-0001"
    "department-id" = "sales"
    "grade-id"      = "G2"
  }

  depends_on = [keycloak_realm_user_profile.employees]
}
