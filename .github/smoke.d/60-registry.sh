#!/usr/bin/env bash
# registry: /v2/ asks a stranger for a password, in upstream's words and the
# default realm, and with the password from 20-secrets.sh it lists the image
# the parameters name, whose layer's bytes match its digest. Asked from inside
# the container, by its busybox wget, but for the stranger's view. The other
# bundles skip it.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
[ "${SMOKE_PROJECT}" = registry ] || exit 0

app=$(service_container app)
auth="Authorization: Basic $(printf 'smoke:%s' "$(sudo cat /rig/registry.password)" | base64 -w0)"
get() { sudo docker exec "${app}" wget -q -O - --header "${auth}" "$@"; }

# Busybox wget prints no header of a 401, so the stranger's view is the rig's
# curl at the container's address.
ip=$(sudo docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "${app}")
headers=$(curl --noproxy '*' -sS -D - -o /dev/null "http://${ip}:5000/v2/")
grep -q '^HTTP/[0-9.]* 401' <<<"${headers}" || die "/v2/ answers without a password: ${headers}"
grep -qi 'Www-Authenticate: Basic realm="Registry Realm"' <<<"${headers}" || die "/v2/ asks in other words: ${headers}"
catalog=$(get http://localhost:5000/v2/_catalog)
[ "$(jq -c .repositories <<<"${catalog}")" = '["team/api"]' ] || die "the registry holds ${catalog}"
manifest=$(get --header 'Accept: application/vnd.oci.image.manifest.v1+json' \
	http://localhost:5000/v2/team/api/manifests/1.4.2)
layer=$(jq -r '.layers[0].digest' <<<"${manifest}")
sum=$(get "http://localhost:5000/v2/team/api/blobs/${layer}" | sha256sum | cut -d' ' -f1)
[ "sha256:${sum}" = "${layer}" ] || die "the layer's bytes do not match its digest ${layer}"
echo "registry: /v2/ asks for a password, and holds team/api:1.4.2"
