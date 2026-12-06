#!/usr/bin/env bash
# The gate dotdash's manager registers through, on the published port as the
# internet reaches it. With registration off, Caddy lets /register through
# only with Authorization: Bearer <register_token>: never with no token set,
# a wrong one, or "Bearer " alone. It sets X-Forwarded-For from the client's
# address, so a registration's allowfrom holds and a forged header does not
# get past it. The facts task says whether the token is set, never the token.
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
set -euo pipefail

# call <path> <curl config> <body>: the response body, then the HTTP status on
# a line of its own. Headers go to curl on stdin, never on its command line.
call() {
	printf '%s' "$2" | curl -q -K - --noproxy '*' -s --max-time 10 -w '\n%{http_code}' --data "$3" "http://127.0.0.1:443$1"
}
status() { call "$@" | tail -1; }
bearer() { printf 'header = "Authorization: Bearer %s"\n' "$1"; }
facts() {
	local out
	out=$(sudo morzer task run facts --output 2>&1) || die "facts failed: $(tail -3 <<<"${out}")"
	grep -m1 '^{' <<<"${out}" || die "facts printed no JSON: ${out}"
}
shape='.zone == "auth.rig.invalid" and .nameserver == "ns.rig.invalid" and .address == "127.0.0.1" and .api_tls == "none"'

out=$(facts)
jq -e "${shape} and .token == false" <<<"${out}" >/dev/null || die "facts with no token: ${out}"
[ "$(status /register '' '')" = 403 ] || die "/register with no token set and registration off is not 403"
[ "$(status /register "$(bearer '')" '')" = 403 ] || die "\"Bearer \" registered with no token set"
curl -q --noproxy '*' -fsS -o /dev/null --max-time 10 http://127.0.0.1:443/health || die "/health does not pass through Caddy"

token=$(random)
printf '%s' "${token}" | sudo morzer secret set register_token >/dev/null || die "could not set register_token"
# The change restarts Caddy, and secret set returns before it is back.
for _ in $(seq 60); do
	[ "$(sudo docker inspect -f '{{.State.Health.Status}}' "$(service_container caddy 2>/dev/null)" 2>/dev/null)" = healthy ] && break
	sleep 1
done
[ "$(status /register '' '')" = 403 ] || die "/register with no header registered"
[ "$(status /register "$(bearer '')" '')" = 403 ] || die "\"Bearer \" alone registered"
[ "$(status /register "$(bearer "$(random)")" '')" = 403 ] || die "a wrong token registered"
echo "${0##*/}: /register refuses no token, a wrong one and \"Bearer \" alone"

# A registration only acme-dns's own address may update, by the token: the
# update from inside the project passes through Caddy only as its
# X-Forwarded-For, since acme-dns sees Caddy's address; the same update from
# outside, forging that header, is refused.
container=$(service_container acme-dns)
ip=$(sudo docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "${container}")
out=$(call /register "$(bearer "${token}")" "{\"allowfrom\": [\"${ip}/32\"]}")
[ "$(tail -1 <<<"${out}")" = 201 ] || die "the token did not register: $(tail -1 <<<"${out}")"
reg=$(sed '$d' <<<"${out}")
jq -e '(.username | length > 0) and (.password | length > 0) and (.subdomain | length > 0)' <<<"${reg}" >/dev/null ||
	die "the token's registration is not one: keys $(jq -c keys <<<"${reg}" 2>/dev/null)"
echo "${0##*/}: Authorization: Bearer <register_token> registers with registration off"
user=$(jq -r .username <<<"${reg}")
key=$(jq -r .password <<<"${reg}")
update="{\"subdomain\": \"$(jq -r .subdomain <<<"${reg}")\", \"txt\": \"$(random | cut -c1-43)\"}"
sudo docker exec "${container}" wget -q -O /dev/null --header "X-Api-User: ${user}" --header "X-Api-Key: ${key}" \
	--post-data "${update}" http://auth.rig.invalid:443/update ||
	die "an update from the address allowfrom names was refused: Caddy's X-Forwarded-For is not read"
forged=$(printf 'header = "X-Api-User: %s"\nheader = "X-Api-Key: %s"\nheader = "X-Forwarded-For: %s"\n' "${user}" "${key}" "${ip}")
[ "$(status /update "${forged}" "${update}")" = 401 ] || die "a forged X-Forwarded-For got past allowfrom"
echo "${0##*/}: allowfrom reads the client's address from Caddy, and a forged X-Forwarded-For does not pass"

out=$(facts)
jq -e "${shape} and .token == true" <<<"${out}" >/dev/null || die "facts with the token set: ${out}"
! grep -qF "${token}" <<<"${out}" || die "facts printed the token"
echo "${0##*/}: facts say whether the token is set, and print no token"
