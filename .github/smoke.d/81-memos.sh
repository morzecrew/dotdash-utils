#!/usr/bin/env bash
# memos: the sign-in page for a stranger, with no first-run page and nothing
# to read or write: registration, memos, users, attachments and link previews
# refused. admin signs in with the admin_password secret, read in the
# container and never printed, and writes a public memo strangers still
# cannot read. In a headless browser on the site's network, the sign-in page
# asks no host but memos; then admission.bash's checks. The other bundles skip
# it.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
[ "${SMOKE_PROJECT}" = memos ] || exit 0
# shellcheck source=admission.bash
. "${SMOKE_HOOKS}/admission.bash"

app=$(service_container app)
ip=$(address "${app}")
api=http://${ip}:5230/api
code() { curl --noproxy '*' -sS -o /dev/null -w '%{http_code}' "$@"; }

curl --noproxy '*' -fsS "http://${ip}:5230/" | grep -q '<title>Memos</title>' || die "/ is not Memos"
profile=$(curl --noproxy '*' -fsS "${api}/instance/profile")
[ "$(jq -c '[.needsSetup, .accessMode]' <<<"${profile}")" = '[false,"INSTANCE_ACCESS_MODE_PRIVATE"]' ] \
	|| die "the instance is ${profile}"
got=$(code -H 'Content-Type: application/json' -d '{"username":"smoke","password":"Smoke-Test-Password-1"}' "${api}/users")
[ "${got}" = 403 ] || die "a stranger registers: ${got}"
for path in /memos /users /users/admin /attachments '/memos/-/linkMetadata?url=http://example.com/'; do
	[ "$(code "${api}${path}")" = 401 ] || die "${path} answers a stranger"
done
refused "${api}/memos" "${api}/users" "${api}/users/admin" "${api}/attachments"
got=$(code -X PATCH -H 'Content-Type: application/json' -d '{"generalSetting":{}}' "${api}/instance/settings/GENERAL")
[ "${got}" = 401 ] || die "a stranger changes a setting: ${got}"

# shellcheck disable=SC2016
token=$(sudo docker exec "${app}" sh -c 'printf %s "$(cat /run/secrets/admin_password)"' \
	| jq -Rc '{passwordCredentials: {username: "admin", password: .}}' \
	| curl --noproxy '*' -fsS -H 'Content-Type: application/json' -d @- "${api}/auth/signin" | jq -r .accessToken)
auth="Authorization: Bearer ${token}"
[ "$(curl --noproxy '*' -fsS -H "${auth}" "${api}/auth/me" | jq -r .user.role)" = ADMIN ] || die "admin is not the admin"
memo=$(curl --noproxy '*' -fsS -H "${auth}" -H 'Content-Type: application/json' \
	-d '{"content":"Standup notes #smoke","visibility":"PUBLIC"}' "${api}/memos" | jq -r .name)
curl --noproxy '*' -fsS -H "${auth}" "${api}/memos" | jq -e --arg m "${memo}" '[.memos[].name] | index($m)' >/dev/null \
	|| die "${memo} is not listed"
[ "$(curl --noproxy '*' -fsS -H "${auth}" "${api}/users" | jq -r '.users[].name')" = users/admin ] || die "a stranger made a user"
[ "$(code "${api}/${memo}")" = 401 ] || die "a stranger reads a public memo"

page=$(browse "http://memos:5230/" "document.querySelector('input[type=password]') ? document.title : ''")
[ "${page}" = Memos ] || die "the sign-in page is ${page}"
admit memos go
echo "memos: sign-in page, no registration, admin with its secret, its public memo kept from strangers, offline"
