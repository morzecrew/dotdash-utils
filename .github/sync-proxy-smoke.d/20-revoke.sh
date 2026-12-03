#!/usr/bin/env bash
# Revoking a machine is deleting its line: once users holds the first login
# alone, the second is refused on both proxies and the check task, which
# signs in with the first, still passes. The two lines go back after.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
# shellcheck source=/dev/null
. /rig/smoke.d/lib.bash

work=$(sudo mktemp -d)
trap 'sudo rm -rf "${work}"' EXIT
# What morzer rendered for the proxy, which no command prints.
sudo cp /run/dotdash-sync-proxy/secrets/users "${work}/users"
sudo grep -v '^backup\.host:' "${work}/users" | sudo morzer secret set users >/dev/null ||
	die "could not set users to the first login alone"
wait_healthy
read -r rc code <<<"$(through http://127.0.0.1:3128 http://example.com:443/)"
[ "${code}" = 407 ] || die "a deleted login still got through the HTTP proxy (${rc} ${code})"
read -r rc code <<<"$(through socks5h://127.0.0.1:1080 https://example.com/)"
[ "${rc}" = 97 ] || die "a deleted login still got through the SOCKS5 proxy (curl exit ${rc})"
out=$(sudo morzer task run check --output 2>&1) || die "the check task failed with one login: ${out}"
sudo cat "${work}/users" | sudo morzer secret set users >/dev/null || die "could not put both logins back"
wait_healthy
read -r rc code <<<"$(through http://127.0.0.1:3128 https://example.com/)"
[ "${rc}" = 0 ] || die "the second login did not get through once its line was back (curl exit ${rc})"
echo "20-revoke.sh: a deleted line's login is refused on both proxies, and works again once its line is back"
