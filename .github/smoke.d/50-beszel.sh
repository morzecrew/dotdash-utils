#!/usr/bin/env bash
# beszel: its login page, its first-run offer closed, and the account made at
# its first start from the email parameter and password_env, signing in as an
# admin. Asked from the rig at the container's address, as the image has no
# shell to ask from. The other bundles skip it.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
[ "${SMOKE_PROJECT}" = beszel ] || exit 0

app=$(service_container app)
ip=$(sudo docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "${app}")
get() { curl --noproxy '*' -fsS "$@"; }

get "http://${ip}:8090/" | grep -q '<title>Beszel</title>' || die "/ is not Beszel's login page"
first=$(get "http://${ip}:8090/api/beszel/first-run")
[ "$(jq -r .firstRun <<<"${first}")" = false ] || die "the first-run page offers an account: ${first}"
pass=$(sudo sed -n 's/^USER_PASSWORD=//p' /run/beszel/secrets/password_env)
role=$(jq -n --arg p "${pass}" '{identity: "admin@example.com", password: $p}' \
	| get -H 'Content-Type: application/json' -d @- "http://${ip}:8090/api/collections/users/auth-with-password" \
	| jq -r .record.role)
[ "${role}" = admin ] || die "the account does not sign in as an admin"
echo "beszel: login page, first run closed, the account signs in"
