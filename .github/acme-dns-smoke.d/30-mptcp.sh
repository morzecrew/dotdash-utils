#!/usr/bin/env bash
# acme-dns listens without Multipath TCP on 53/tcp and 443: Go 1.24+
# programs do by default, and on a kernel without the October 2026 fix an
# IPv4 MPTCP listener can be taken over remotely; the compose sets
# GODEBUG=multipathtcp=0.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh

if [ ! -e /proc/sys/net/mptcp/enabled ] || ! ss -Mltn >/dev/null 2>&1; then
  echo "30-mptcp.sh: no MPTCP in this kernel or ss; nothing to check"
  exit 0
fi
pid=$(sudo docker inspect -f '{{.State.Pid}}' "$(service_container acme-dns)")
m=$(sudo nsenter -t "${pid}" -n ss -MltnH | grep '^mptcp' || true)
[ -z "${m}" ] || die "acme-dns listens with MPTCP: ${m}"
echo "30-mptcp.sh: acme-dns listens without MPTCP"
