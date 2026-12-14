#!/usr/bin/env bash
# gotify: its login page; admin signs in with the admin_password secret and
# not with upstream's admin/admin; registration closed. Asked from inside the
# container, which has curl and publishes no port; the password is read there
# and never printed. The other bundles skip it.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
[ "${SMOKE_PROJECT}" = gotify ] || exit 0

app=$(service_container app)
get() { sudo docker exec "${app}" curl -sS "$@"; }

get -f http://localhost:8080/ | grep -q '<title>Gotify</title>' || die "/ is not Gotify's login page"
code=$(get -o /dev/null -w '%{http_code}' -u admin:admin http://localhost:8080/current/user)
[ "${code}" = 401 ] || die "admin/admin answers ${code}"
# shellcheck disable=SC2016
user=$(sudo docker exec "${app}" sh -c \
	'curl -fsS -u "admin:$(cat /run/secrets/admin_password)" http://localhost:8080/current/user')
[ "$(jq -r 'select(.admin) | .name' <<<"${user}")" = admin ] || die "admin does not sign in with admin_password"
code=$(get -o /dev/null -w '%{http_code}' -H 'Content-Type: application/json' \
	-d '{"name":"smoke","pass":"Smoke-Test-Password-1"}' http://localhost:8080/user)
[ "${code}" = 401 ] || [ "${code}" = 403 ] || die "a stranger registers: ${code}"
# The data generation morzer recorded from hooks/migrate, as the manifest
# declares it.
release=$(sudo morzer status --json | jq -c .data.current_release)
want=$(sudo sed -n 's/^  database_schema_produces: *\([0-9][0-9]*\).*/\1/p' "$(jq -r .root <<<"${release}")/manifest.yaml")
got=$(jq -r '.schema_at_install // "none"' <<<"${release}")
[ "${got}" = "${want:-none declared}" ] || die "morzer recorded generation ${got}, and the manifest declares ${want:-none}"
echo "gotify: login page, admin with its secret, registration closed, $(get http://localhost:8080/version | jq -r .version), generation ${got}"
