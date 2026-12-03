#!/usr/bin/env bash
# The check task passes on a fresh install, and says what the rig's init
# arguments make it say: example.com, listed, completes its handshake through
# both proxies; localhost, listed but loopback, is refused. Then the same
# from the rig, through the published ports, with the second login: a
# listed name goes through, an unlisted one and a client without a login
# don't.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
# shellcheck source=/dev/null
. /rig/smoke.d/lib.bash

out=$(sudo morzer task run check --output 2>&1) || die "the check task failed: ${out}"
for p in "http (CONNECT)" socks5; do
	grep -qF "ok    ${p}: example.com:443 completes its TLS handshake through it" <<<"${out}" ||
		die "the check task saw no handshake to example.com through ${p}: ${out}"
	grep -qF "skip  ${p}: localhost:443 is refused: a private address" <<<"${out}" ||
		die "the check task did not see localhost refused through ${p}: ${out}"
done
! grep -q '^FAIL' <<<"${out}" || die "the check task failed a check: ${out}"
echo "10-check.sh: the check task passes, with a listed name's handshake through both proxies"

read -r rc code <<<"$(through http://127.0.0.1:3128 https://example.com/)"
[ "${rc}" = 0 ] || die "a listed name did not go through the published HTTP proxy (curl exit ${rc})"
read -r rc code <<<"$(through socks5h://127.0.0.1:1080 https://example.com/)"
[ "${rc}" = 0 ] || die "a listed name did not go through the published SOCKS5 proxy (curl exit ${rc})"
read -r rc code <<<"$(through http://127.0.0.1:3128 http://example.org:443/)"
[ "${code}" = 403 ] || die "an unlisted name was not refused through the published HTTP proxy (${rc} ${code})"
read -r rc code <<<"$(through socks5h://127.0.0.1:1080 http://example.org:443/)"
[ "${code}" = 403 ] || die "an unlisted name was not refused through the published SOCKS5 proxy (${rc} ${code})"
read -r rc code <<<"$(through http://127.0.0.1:3128 https://example.com:8443/)"
[ "${rc}" != 0 ] || die "a listed name on an unlisted port went through"
# A forwarded request rather than CONNECT, whose 407 curl reports as a failure.
read -r rc code <<<"$(through http://127.0.0.1:3128 http://example.com:443/ -)"
[ "${code}" = 407 ] || die "the published HTTP proxy let a client without a login through (${rc} ${code})"
echo "10-check.sh: through the published ports, a listed name goes through, and an unlisted name or port, or no login, does not"
