#!/usr/bin/env bash
# destinations as text: one name per line, with comments and a blank line,
# reaches what it lists and nothing else, and the check task reads it the
# same way. The rig's comma-separated value goes back after.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
# shellcheck source=/dev/null
. /rig/smoke.d/lib.bash

printf '# what morzer targets reach\n\nexample.com   # the store\n*.example.org\nlocalhost\n' |
	sudo morzer config set --set-file destinations=- >/dev/null || die "could not set destinations as lines"
wait_healthy
read -r rc _ <<<"$(through http://127.0.0.1:3128 https://example.com/)"
[ "${rc}" = 0 ] || die "a name on its own line did not go through (curl exit ${rc})"
read -r rc code <<<"$(through http://127.0.0.1:3128 http://example.net:443/)"
[ "${code}" = 403 ] || die "a name off the lines got through (${rc} ${code})"
out=$(sudo morzer task run check --output 2>&1) || die "the check task failed on destinations as lines: ${out}"
grep -qF "example.com:443 completes its TLS handshake through it" <<<"${out}" ||
	die "the check task did not read example.com from its line: ${out}"
! grep -qF 'the store' <<<"${out}" || die "the check task took a comment for a name: ${out}"
printf 'example.com,localhost\n' | sudo morzer config set --set-file destinations=- >/dev/null ||
	die "could not put the rig's destinations back"
wait_healthy
echo "15-lines.sh: destinations one per line, with comments, reaches what it lists and nothing else"
