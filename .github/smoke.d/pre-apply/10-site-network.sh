#!/usr/bin/env bash
# The network of the site in front, which a bundle here joins and never
# creates: on a machine the site's own bundle made it first. For an app
# admitted by admission.bash, it is internal, so its workflow in the smoke
# reaches nothing outside the network.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
internal=()
case "${SMOKE_PROJECT}" in
cyberchef | memos | dufs) internal=(--internal) ;;
esac
for network in dotdash_edge dotdash-relay_edge; do
	docker network inspect "${network}" >/dev/null 2>&1 || docker network create ${internal[@]+"${internal[@]}"} "${network}" >/dev/null
done
echo "the sites' networks are there${internal[*]:+, internal}"
