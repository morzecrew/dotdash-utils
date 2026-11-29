#!/usr/bin/env bash
# No app listens with Multipath TCP: Go 1.24+ programs (beszel, gotify, the
# registry) do by default, and on a kernel without the October 2026 fix an
# IPv4 MPTCP listener can be taken over remotely. Each Go app's compose sets
# GODEBUG=multipathtcp=0; the others never listen with it.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh

if [ ! -e /proc/sys/net/mptcp/enabled ] || ! ss -Mltn >/dev/null 2>&1; then
  echo "90-mptcp.sh: no MPTCP in this kernel or ss; nothing to check"
  exit 0
fi
pid=$(sudo docker inspect -f '{{.State.Pid}}' "$(service_container app)")
m=$(sudo nsenter -t "${pid}" -n ss -MltnH | grep '^mptcp' || true)
[ -z "${m}" ] || die "${SMOKE_PROJECT}'s app listens with MPTCP: ${m}"
echo "90-mptcp.sh: ${SMOKE_PROJECT}'s app listens without MPTCP"
