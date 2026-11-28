#!/usr/bin/env bash
# vaultwarden: nothing but the login page is public, on the image Renovate
# last moved to. Signups refused, /admin disabled, and /api/config naming the
# site's https address. Asked from inside the container, which has curl and
# publishes no port. The other bundles skip it.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
[ "${SMOKE_PROJECT}" = vaultwarden ] || exit 0

app=$(service_container app)
get() { sudo docker exec "${app}" curl -sS "$@"; }

get -f -o /dev/null http://localhost:8080/ || die "/ did not answer"
admin=$(get http://localhost:8080/admin)
grep -q 'admin panel is disabled' <<<"${admin}" || die "/admin is not disabled: ${admin}"
signup=$(get -H 'Content-Type: application/json' -d '{"email":"smoke@example.com"}' \
	http://localhost:8080/identity/accounts/register/send-verification-email)
grep -q 'Registration not allowed' <<<"${signup}" || die "signup was not refused: ${signup}"
config=$(get http://localhost:8080/api/config)
[ "$(jq -r .environment.vault <<<"${config}")" = https://vault.example.com ] \
	|| die "/api/config names $(jq -r .environment.vault <<<"${config}"), not the domain"
[ "$(jq -r .settings.disableUserRegistration <<<"${config}")" = true ] || die "/api/config offers registration"
echo "vaultwarden: login page only, $(jq -r .version <<<"${config}")"
