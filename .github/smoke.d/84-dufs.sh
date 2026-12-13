#!/usr/bin/env bash
# dufs: every path but its health check asks a stranger for a password, and
# no write, WebDAV's included, lands; a file put in its volume on the machine,
# as the operator does, is read with the password pre-apply/20-secrets.sh
# set, and listed in a headless browser on the site's network asking no host
# but dufs, while a write, an archive or a link out of the volume is refused
# even signed in, and the page offers no upload, delete, search or archive;
# then admission.bash's checks. The other bundles skip it.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
[ "${SMOKE_PROJECT}" = dufs ] || exit 0
# shellcheck source=admission.bash
. "${SMOKE_HOOKS}/admission.bash"

app=$(service_container app)
ip=$(address "${app}")
pass=$(sudo cat /rig/dufs.password)
code() { curl --noproxy '*' -sS -o /dev/null -w '%{http_code}' "$@"; }

[ "$(curl --noproxy '*' -fsS "http://${ip}:5000/__dufs__/health")" = '{"status":"OK"}' ] || die "no health check"
for path in / /notes.txt '/?q=notes' '/?json' '/notes.txt?tokengen'; do
	[ "$(code "http://${ip}:5000${path}")" = 401 ] || die "${path} answers a stranger"
done
for method in MKCOL COPY MOVE PROPPATCH LOCK; do
	[ "$(code -X "${method}" -H 'Destination: http://dufs/moved.txt' "http://${ip}:5000/notes.txt")" = 401 ] \
		|| die "${method} answers a stranger"
done
curl --noproxy '*' -sS -D - -o /dev/null "http://${ip}:5000/" | grep -qi '^Www-Authenticate: Basic realm="DUFS"' \
	|| die "/ asks in other words"
refused "http://${ip}:5000/" "http://${ip}:5000/notes.txt"

# The operator's files, put in the volume on the machine: a note, and a link
# out of it.
volume=$(sudo docker inspect "${app}" | jq -r '.[0].Mounts[] | select(.Destination == "/srv") | .Name')
sudo docker pull -q "${BROWSER}" >/dev/null
sudo docker run --rm -v "${volume}:/srv" --entrypoint sh "${BROWSER}" -c \
	'printf dotdash >/srv/notes.txt && ln -sf /etc/hostname /srv/host'
[ "$(curl --noproxy '*' -fsS -u "smoke:${pass}" "http://${ip}:5000/notes.txt")" = dotdash ] || die "notes.txt reads otherwise"
for try in "-T /etc/hostname http://${ip}:5000/up.txt" "-X DELETE http://${ip}:5000/notes.txt" \
	"-X MKCOL http://${ip}:5000/new/" "http://${ip}:5000/?zip" "http://${ip}:5000/host"; do
	# shellcheck disable=SC2086 # each try is curl's words
	got=$(code -u "smoke:${pass}" ${try})
	[ "${got}" -ge 400 ] && [ "${got}" -lt 500 ] || die "signed in, ${try} answers ${got}"
done
jq -e '[.allow_upload, .allow_delete, .allow_search, .allow_archive] == [false, false, false, false]' \
	<<<"$(curl --noproxy '*' -fsS -u "smoke:${pass}" "http://${ip}:5000/?json")" >/dev/null || die "the page offers more than reading"
listed=$(browse "http://smoke:${pass}@dufs:5000/" \
	"[...document.querySelectorAll('a')].map(a => a.textContent.trim()).find(t => t === 'notes.txt')")
[ "${listed}" = notes.txt ] || die "the page lists ${listed}"
admit dufs
echo "dufs: a password at every path but its health check, nothing written, notes.txt read and listed offline asking dufs alone"
