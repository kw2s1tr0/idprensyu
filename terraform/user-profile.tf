locals {
  employee_attributes = {
    "company-id"    = "会社ID"
    "employee-id"   = "社員ID"
    "department-id" = "部署ID"
    "grade-id"      = "等級ID"
  }

  # User Profile は設定全体を管理するため、標準項目も定義する。
  standard_user_attributes = [
    {
      name = "username", required = false
      validators = {
        length                         = { min = "3", max = "255" }
        username-prohibited-characters = {}
        up-username-not-idn-homograph  = {}
      }
    },
    {
      name = "email", required = true
      validators = {
        email  = {}
        length = { max = "255" }
      }
    },
    {
      name = "firstName", required = false
      validators = {
        length                            = { max = "255" }
        person-name-prohibited-characters = {}
      }
    },
    {
      name = "lastName", required = false
      validators = {
        length                            = { max = "255" }
        person-name-prohibited-characters = {}
      }
    },
  ]
}

resource "keycloak_realm_user_profile" "employees" {
  realm_id = keycloak_realm.practice.id

  dynamic "attribute" {
    for_each = local.standard_user_attributes
    content {
      name               = attribute.value.name
      display_name       = format("$%s", "{${attribute.value.name}}")
      required_for_roles = attribute.value.required ? ["user"] : []

      permissions {
        view = ["admin", "user"]
        edit = ["admin", "user"]
      }

      dynamic "validator" {
        for_each = attribute.value.validators
        content {
          name   = validator.key
          config = validator.value
        }
      }
    }
  }

  dynamic "attribute" {
    for_each = local.employee_attributes
    content {
      name         = attribute.key
      display_name = attribute.value

      permissions {
        view = ["admin", "user"]
        edit = ["admin"]
      }
    }
  }

}
