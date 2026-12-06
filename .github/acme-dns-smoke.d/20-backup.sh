#!/usr/bin/env bash
# What every update starts with: a backup of the registrations, encrypted for
# the installation's recipients. The rig runs init with
# --no-recovery-recipient, so the recipient is the machine's own key: here
# the secret state's, once 15-token.sh has set a secret; at the update
# smoke's pre-update backup, before any, the key morzer (0.17.1) falls back
# to.
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
set -euo pipefail

out=$(sudo morzer backup --no-push 2>&1) || die "backup failed: $(tail -3 <<<"${out}")"
echo "20-backup.sh: the registrations back up with the rig's recipients"
