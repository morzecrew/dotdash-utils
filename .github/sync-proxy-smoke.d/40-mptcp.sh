#!/usr/bin/env bash
# The proxy listens without Multipath TCP on its published ports: Go 1.24+
# programs do by default, and on a kernel without the October 2026 fix an
# IPv4 MPTCP listener can be taken over remotely; the compose sets
# GODEBUG=multipathtcp=0.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh

if [ ! -e /proc/sys/net/mptcp/enabled ] || ! ss -Mltn >/dev/null 2>&1; then
  echo "40-mptcp.sh: no MPTCP in this kernel or ss; nothing to check"
  exit 0
fi
pid=$(sudo docker inspect -f '{{.State.Pid}}' "$(service_container proxy)")
# Xray's ports alone: Docker's embedded DNS listens in the same namespace.
m=$(sudo nsenter -t "${pid}" -n ss -MltnH | grep -E '^mptcp.*:(1080|3128|10809)[[:space:]]' || true)
[ -z "${m}" ] || die "the proxy listens with MPTCP: ${m}"
echo "40-mptcp.sh: the proxy listens without MPTCP"
