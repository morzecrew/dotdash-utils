#!/usr/bin/env bash
# uptime-kuma: its status page at / for the domain, with the monitor the
# parameters give, and its first-run setup closed: the socket says no setup is
# needed and refuses one. Asked from inside the container, which has curl and
# node and publishes no port. The other bundles skip it.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
[ "${SMOKE_PROJECT}" = uptime-kuma ] || exit 0

app=$(service_container app)
get() { sudo docker exec "${app}" curl -fsS "$@"; }

page=$(get -H 'Host: status.example.com' http://localhost:3001/)
grep -q '<title>Example</title>' <<<"${page}" || die "/ is not the status page"
api=$(get http://localhost:3001/api/status-page/example)
[ "$(jq -r '.publicGroupList[0].monitorList[0].name' <<<"${api}")" = Website ] \
	|| die "the status page does not show the monitor: ${api}"
# shellcheck disable=SC2016
setup=$(sudo docker exec "${app}" node -e '
const { io } = require("/app/node_modules/socket.io-client");
const s = io("http://localhost:3001", { transports: ["websocket"] });
const ask = (...a) => new Promise((r) => s.timeout(10000).emit(...a, (e, res) => r(e ? "no answer" : res)));
s.once("loginRequired", async () => {
	const need = await ask("needSetup");
	const res = await ask("setup", "smoke", "Smoke-Test-Password-1");
	console.log(`${need} ${res.ok}`);
	process.exit(0);
});
setTimeout(() => { console.log("no answer"); process.exit(0); }, 20000);')
[ "${setup}" = "false false" ] || die "the first-run setup is open: needSetup, setup ok = ${setup}"
# The data generation morzer recorded from hooks/migrate, as the manifest
# declares it.
release=$(sudo morzer status --json | jq -c .data.current_release)
want=$(sudo sed -n 's/^  database_schema_produces: *\([0-9][0-9]*\).*/\1/p' "$(jq -r .root <<<"${release}")/manifest.yaml")
got=$(jq -r '.schema_at_install // "none"' <<<"${release}")
[ "${got}" = "${want:-none declared}" ] || die "morzer recorded generation ${got}, and the manifest declares ${want:-none}"
echo "uptime-kuma: the status page at /, setup closed, generation ${got}"
