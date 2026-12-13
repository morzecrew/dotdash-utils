#!/usr/bin/env bash
# What a browser gets, asked from the rig's documentation addresses as a
# visitor's, through Caddy on the host's network: /where on each family's name
# answers with the visitor's own address, not Docker's or a forged one, and
# with the fixture's estimate; the page carries its CSP; and nothing of the
# visitor is in either container's log, an access log line least of all.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh

name=check.rig.invalid
month=$(date -u +%Y-%m)
# get <name> <address> <path> [curl args]: headers, a blank line, the body.
get() {
	local host=$1 addr=$2 path=$3
	shift 3
	curl -q --noproxy '*' -sk -D - --max-time 10 --resolve "${host}:443:${addr}" "$@" "https://${host}${path}"
}
body() { sed '1,/^\r$/d'; }
header() { grep -i "^$1:" | cut -d' ' -f2- | tr -d '\r'; }

# geoip fetches the fixture at its start: an estimate once it holds it.
for _ in $(seq 60); do
	out=$(get "v4.${name}" 203.0.113.42 /where | body)
	jq -e '.estimated != null' <<<"${out}" >/dev/null 2>&1 && break
	sleep 2
done
jq -e '.estimated != null' <<<"${out}" >/dev/null || die "geoip took no database from the fixture: ${out}"

out=$(get "v4.${name}" 203.0.113.42 /where -H 'Accept-Language: en-GB,en;q=0.8' -H 'X-Forwarded-For: 192.0.2.10')
jq -e --arg s "DB-IP Lite ${month}" '.where == 1 and .address == "203.0.113.42" and .family == 4
  and .accept_language == "en-GB,en;q=0.8"
  and .estimated == {"country": "XA", "region": "West Region", "city": "Alpha", "timezone": null, "source": $s}' \
	<<<"$(body <<<"${out}")" >/dev/null || die "v4's /where is not the visitor's: ${out}"
[ "$(header Access-Control-Allow-Origin <<<"${out}")" = "https://${name}" ] || die "v4's /where allows another origin: ${out}"
[ "$(header Cache-Control <<<"${out}")" = no-store ] || die "v4's /where may be cached: ${out}"
out=$(get "v4.${name}" 203.0.113.42 /where -X POST)
grep -q '^HTTP/[0-9.]* 405' <<<"${out}" || die "v4's /where took a POST: $(head -1 <<<"${out}")"
[ "$(header Cache-Control <<<"${out}")" = no-store ] || die "v4's /where refusal may be cached: ${out}"
echo "10-where.sh: v4's /where names the visitor's IPv4 address, not a forged one, with its estimate, for the page's origin alone"

out=$(get "v6.${name}" '[2001:db8:a::42]' /where)
jq -e --arg s "DB-IP Lite ${month}" '.where == 1 and .address == "2001:db8:a::42" and .family == 6
  and .estimated == {"country": "AQ", "region": null, "city": "Troll", "timezone": "Antarctica/Troll", "source": $s}' \
	<<<"$(body <<<"${out}")" >/dev/null || die "v6's /where is not the visitor's: ${out}"
[ "$(header Access-Control-Allow-Origin <<<"${out}")" = "https://${name}" ] || die "v6's /where allows another origin: ${out}"
echo "10-where.sh: v6's /where names the visitor's IPv6 address, with its estimate"

out=$(get "${name}" 203.0.113.42 /)
grep -q '^HTTP/[0-9.]* 200' <<<"${out}" || die "the page did not answer 200: $(head -1 <<<"${out}")"
csp="default-src 'self'; connect-src 'self' https://v4.${name} https://v6.${name}"
[ "$(header Content-Security-Policy <<<"${out}")" = "${csp}" ] || die "the page's CSP is not ${csp}: ${out}"
[ "$(header Referrer-Policy <<<"${out}")" = no-referrer ] || die "the page sends a referrer"
! grep -qi '^set-cookie:' <<<"${out}" || die "the page sets a cookie"
grep -qF 'href="https://db-ip.com"' <<<"${out}" || die "the page has no DB-IP credit"
for f in check.js style.css; do
	grep -q '^HTTP/[0-9.]* 200' <<<"$(get "${name}" 203.0.113.42 "/${f}")" || die "/${f} is not served"
done
grep -q '^HTTP/[0-9.]* 404' <<<"$(get "v4.${name}" 203.0.113.42 /)" || die "v4 serves more than /where"
grep -q '^HTTP/[0-9.]* 404' <<<"$(get "${name}" 203.0.113.42 /where)" || die "the page's name answers /where"
echo "10-where.sh: the page, its CSP and no cookie; v4 answers /where alone"

ports=$(netstat -ltnu 2>/dev/null || ss -ltnu)
! grep -qE '[:.]80[[:space:]]' <<<"${ports}" || die "something listens on port 80: ${ports}"
! grep -E '^udp' <<<"${ports}" | grep -qE '[:.]443[[:space:]]' || die "Caddy listens on UDP 443"
echo "10-where.sh: Caddy listens on TCP 443 alone, never on 80 or UDP"

for service in caddy geoip; do
	log=$(sudo docker logs "$(service_container "${service}")" 2>&1)
	! grep -qE '203\.0\.113\.42|2001:db8:a::42|192\.0\.2\.10|en-GB' <<<"${log}" ||
		die "${service}'s log holds a visitor's address or header: $(grep -E '203\.0\.113\.42|2001:db8:a::42|192\.0\.2\.10|en-GB' <<<"${log}" | head -3)"
	! grep -q 'http\.log\.access' <<<"${log}" || die "${service} wrote an access log line"
done
echo "10-where.sh: neither Caddy's log nor geoip's holds a visitor's address or header"
