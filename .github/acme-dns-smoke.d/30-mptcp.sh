#!/usr/bin/env bash
# acme-dns listens without Multipath TCP on 53/tcp, and Caddy on 443: Go
# 1.24+ programs do by default, and on a kernel without the October 2026 fix
# an IPv4 MPTCP listener can be taken over remotely; the compose sets
# GODEBUG=multipathtcp=0.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh

if [ ! -e /proc/sys/net/mptcp/enabled ] || ! ss -Mltn >/dev/null 2>&1; then
  echo "30-mptcp.sh: no MPTCP in this kernel or ss; nothing to check"
  exit 0
fi
for service in acme-dns caddy; do
  pid=$(sudo docker inspect -f '{{.State.Pid}}' "$(service_container "${service}")")
  m=$(sudo nsenter -t "${pid}" -n ss -MltnH | grep '^mptcp' || true)
  [ -z "${m}" ] || die "${service} listens with MPTCP: ${m}"
done
echo "30-mptcp.sh: acme-dns and Caddy listen without MPTCP"
