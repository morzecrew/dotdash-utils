#!/usr/bin/env bash
# A backup, which every update starts with: Caddy's certificates, and not
# geoip's database, which the manifest leaves out and geoip fetches again.
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
set -euo pipefail

out=$(sudo morzer backup --no-push 2>&1) || die "backup failed: $(tail -3 <<<"${out}")"
echo "20-backup.sh: a backup goes through, with geoip's volume left out"
