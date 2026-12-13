#!/usr/bin/env bash
# cyberchef: the app at / for a stranger, who can write nothing to it; in a
# headless browser on the site's network, which reaches nothing outside it, a
# recipe in the address bakes "dotdash" into its SHA-256, the page asking no
# host but cyberchef; then admission.bash's checks. The other bundles skip it.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
[ "${SMOKE_PROJECT}" = cyberchef ] || exit 0
# shellcheck source=admission.bash
. "${SMOKE_HOOKS}/admission.bash"

ip=$(address "$(service_container app)")
curl --noproxy '*' -fsS "http://${ip}:8080/" | grep -q '<title>CyberChef</title>' || die "/ is not CyberChef"
refused "http://${ip}:8080/" "http://${ip}:8080/index.html" "http://${ip}:8080/smoke.txt"
code=$(curl --noproxy '*' -sS -o /dev/null -w '%{http_code}' "http://${ip}:8080/smoke.txt")
[ "${code}" = 404 ] || die "a stranger's write left /smoke.txt: ${code}"
hash=$(browse "http://cyberchef:8080/#recipe=SHA2('256',64,160)&input=ZG90ZGFzaA" \
	"document.querySelector('#output-text .cm-content')?.innerText.trim()")
[ "${hash}" = e241cc08db55b000686198c9892fb92dea8b128e656366cd6b2aa8bbe23476e8 ] || die "the recipe baked ${hash}"
admit cyberchef
echo "cyberchef: the app at /, nothing written, a recipe baked offline asking cyberchef alone"
