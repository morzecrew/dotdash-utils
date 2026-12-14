#!/usr/bin/env bash
# memos: the sign-in page for a stranger, with no first-run page and nothing
# to read or write, over REST or Connect: registration, memos, users,
# attachments, link previews, shares, webhooks and settings refused. admin
# signs in with the admin_password secret, read in the container and never
# printed, and writes a public memo strangers still cannot read, by the API,
# its page or a feed. In a headless browser on the site's network, the sign-in page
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
user='{"username":"smoke","password":"Smoke-Test-Password-1"}'
got=$(code -H 'Content-Type: application/json' -d "${user}" "${api}/users")
[ "${got}" = 403 ] || die "a stranger registers: ${got}"
got=$(code -H 'Content-Type: application/json' -d "{\"user\":${user}}" "http://${ip}:5230/memos.api.UserService/CreateUser")
[ "${got}" = 403 ] || die "a stranger registers over Connect: ${got}"
for rpc in MemoService/CreateMemo MemoService/CreateMemoShare UserService/CreateUserWebhook InstanceService/UpdateInstanceSetting; do
	got=$(code -H 'Content-Type: application/json' -d '{}' "http://${ip}:5230/memos.api.${rpc}")
	[ "${got}" = 401 ] || die "a stranger calls ${rpc}: ${got}"
done
for path in /memos /users /users/admin /attachments '/memos/-/linkMetadata?url=http://example.com/'; do
	[ "$(code "${api}${path}")" = 401 ] || die "${path} answers a stranger"
done
refused "${api}/memos" "${api}/users" "${api}/users/admin" "${api}/users/admin/webhooks" "${api}/attachments"
for setting in GENERAL ACCESS STORAGE; do
	got=$(code -X PATCH -H 'Content-Type: application/json' -d '{}' "${api}/instance/settings/${setting}")
	[ "${got}" = 401 ] || die "a stranger changes ${setting}: ${got}"
done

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
refused "${api}/${memo}" "${api}/${memo}/shares"
html=$(curl --noproxy '*' -fsS "http://${ip}:5230/${memo}")
! grep -q 'Standup notes' <<<"${html}" || die "its page names the memo"
for feed in /explore/rss.xml /u/admin/rss.xml; do
	[ "$(code "http://${ip}:5230${feed}")" = 404 ] || die "${feed} is served"
done

page=$(browse "http://memos:5230/" "document.querySelector('input[type=password]') ? document.title : ''")
[ "${page}" = Memos ] || die "the sign-in page is ${page}"
admit memos go
# The data generation morzer recorded from hooks/migrate, as the manifest
# declares it.
release=$(sudo morzer status --json | jq -c .data.current_release)
want=$(sudo sed -n 's/^  database_schema_produces: *\([0-9][0-9]*\).*/\1/p' "$(jq -r .root <<<"${release}")/manifest.yaml")
got=$(jq -r '.schema_at_install // "none"' <<<"${release}")
[ "${got}" = "${want:-none declared}" ] || die "morzer recorded generation ${got}, and the manifest declares ${want:-none}"
echo "memos: sign-in page, no registration, admin with its secret, its public memo kept from strangers, offline, generation ${got}"
