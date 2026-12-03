#!/usr/bin/env bash
# The users secret, which takes a form a random value lacks: two machines'
# logins as an operator keeps them, with a comment and a machine's name. The
# check task signs in with the first; the hooks with the second, kept in
# /rig for root alone. Nothing is printed.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
second=$(random)
(umask 077 && printf 'backup.host:%s' "${second}" | sudo tee /rig/sync-proxy.login >/dev/null)
printf '# <user>:<password> [# machine]\nrelay-1:%s   # relay-1.example.net\n\nbackup.host:%s\n' "$(random)" "${second}" |
	sudo morzer secret set users
echo "users holds two logins"
