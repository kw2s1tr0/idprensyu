#!/bin/sh
set -eu

: "${KEYCLOAK_URL:?}" "${KEYCLOAK_REALM:?}" "${KEYCLOAK_USER:?}" "${KEYCLOAK_PASSWORD:?}"

response=$(printf '%s' "$KEYCLOAK_PASSWORD" | curl -fsS --max-time 30 \
    --data 'grant_type=password&client_id=admin-cli&username=admin' \
    --data-urlencode 'password@-' "$KEYCLOAK_URL/realms/master/protocol/openid-connect/token")
token=$(printf '%s' "$response" | jq -er '.access_token | select(type == "string" and length > 0)')
curl -fsS --max-time 30 -H "Authorization: Bearer $token" \
    -X PUT --json '["webauthn-register-passwordless"]' \
    "$KEYCLOAK_URL/admin/realms/$KEYCLOAK_REALM/users/$KEYCLOAK_USER/execute-actions-email"
echo "Sent the demo employee's passkey registration email."
