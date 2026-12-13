# shellcheck shell=bash
# What admits a cover app added after the first five, sourced by its smoke
# hook after smoke-lib.sh, which gives `die`. The hook runs the app's ordinary
# workflow, as a stranger and in a browser where it has one (browse), then
# `admit`: the container keeps the hardening every app keeps, sits on one
# network, which pre-apply/10-site-network.sh made internal so the workflow
# reached nothing outside, and stayed under its memory cap.

# Chrome's headless shell, pinned here alone: it never ships in a bundle.
BROWSER=docker.io/chromedp/headless-shell:160.0.8195.19@sha256:d37e2e4618c3c2616e71c17a22df2689c5c22ce526972fb759b60d009251832b

# The app's address on the site's network, from the rig.
address() {
	sudo docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$1"
}

# refused <url>...: every write a stranger tries on each is refused, 4xx, or
# 501 where the server has no such method there.
refused() {
	local url method code
	for url in "$@"; do
		for method in PUT POST DELETE PATCH; do
			code=$(curl --noproxy '*' -sS -o /dev/null -w '%{http_code}' -X "${method}" --data smoke "${url}")
			[ "${code}" -ge 400 ] && [ "${code}" -lt 500 ] || [ "${code}" = 501 ] || die "${method} ${url} answers ${code}"
		done
	done
}

# browse <url> <expression>: opens url in a headless browser on the app's
# network and prints what the expression gives once it gives anything, within
# a minute. Dies if it never does, or if the page asked any host but url's,
# as Chrome's own log of every request it made says.
browse() {
	local url=$1 expression=$2 host network out pid target session got='' asked
	host=${url#*://} && host=${host%%/*} && host=${host##*@} && host=${host%%:*}
	network=$(sudo docker inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$k}}{{end}}' "$(service_container app)")
	out=$(mktemp -d)
	sudo docker pull -q "${BROWSER}" >/dev/null
	# Chrome reads the DevTools protocol on its fd 3 and answers on fd 4, each
	# message ending in a NUL: here, the container's stdin and stdout.
	coproc CHROME {
		sudo docker run -i --rm --network "${network}" -v "${out}:/out" --entrypoint sh "${BROWSER}" -c \
			'exec /headless-shell/headless-shell --no-sandbox --remote-debugging-pipe --log-net-log=/out/net.json about:blank 3<&0 4>&1 >/dev/null 2>&1'
	}
	pid=${CHROME_PID}
	exec {CDP_TO}>&"${CHROME[1]}" {CDP_FROM}<&"${CHROME[0]}"
	CDP_ID=0
	cdp Target.createTarget "$(jq -cn --arg u "${url}" '{url: $u}')"
	target=$(jq -r .result.targetId <<<"${CDP_ANSWER}")
	cdp Target.attachToTarget "$(jq -cn --arg t "${target}" '{targetId: $t, flatten: true}')"
	session=$(jq -r .result.sessionId <<<"${CDP_ANSWER}")
	for _ in $(seq 60); do
		cdp Runtime.evaluate "$(jq -cn --arg e "${expression}" '{expression: $e, returnByValue: true}')" "${session}"
		got=$(jq -r '.result.result.value // empty' <<<"${CDP_ANSWER}")
		[ -z "${got}" ] || break
		sleep 1
	done
	cdp Browser.close '{}'
	exec {CDP_TO}>&- {CDP_FROM}<&-
	wait "${pid}" || true
	[ -n "${got}" ] || die "${url} never gave ${expression}"
	asked=$(sudo jq -r '.events[].params.url? // empty' "${out}/net.json" | sed -En 's#^[a-z]+://([^/:]+).*#\1#p' | sort -u)
	[ "${asked}" = "${host}" ] || die "the page asked $(tr '\n' ' ' <<<"${asked}")where it may ask ${host} alone"
	printf '%s\n' "${got}"
}

# cdp <method> <params> [session]: sends browse's browser one command and
# leaves its answer in CDP_ANSWER, past the events that come first.
cdp() {
	CDP_ID=$((CDP_ID + 1))
	jq -cjn --argjson id "${CDP_ID}" --arg m "$1" --argjson p "$2" --arg s "${3:-}" \
		'{id: $id, method: $m, params: $p} + if $s == "" then {} else {sessionId: $s} end' >&"${CDP_TO}"
	printf '\0' >&"${CDP_TO}"
	while IFS= read -r -d '' -t 30 CDP_ANSWER <&"${CDP_FROM}"; do
		[ "$(jq -r '.id // empty' <<<"${CDP_ANSWER}")" != "${CDP_ID}" ] || return 0
	done
	die "the browser did not answer $1"
}

# admit <alias> [go]: the app's container publishes no port and is
# read-only, with no capability and no new privileges, a memory and a process
# cap, on one network, internal, as <alias>, and a Go app with
# GODEBUG=multipathtcp=0; and its cgroup's peak stayed within three quarters
# of the cap, so a peak near it raises the cap a tier, with nothing killed for
# memory.
admit() {
	local alias=$1 go=${2:-} app inspect network cgroup peak max kills
	app=$(service_container app)
	inspect=$(sudo docker inspect "${app}" | jq '.[0]')
	jq -e '.HostConfig.ReadonlyRootfs' <<<"${inspect}" >/dev/null || die "its root is writable"
	[ "$(jq -c '[.HostConfig.CapDrop, .HostConfig.CapAdd]' <<<"${inspect}")" = '[["ALL"],null]' ] \
		|| die "its capabilities are $(jq -c '[.HostConfig.CapDrop, .HostConfig.CapAdd]' <<<"${inspect}")"
	jq -e '.HostConfig.SecurityOpt | index("no-new-privileges:true")' <<<"${inspect}" >/dev/null || die "it may gain privileges"
	jq -e '.HostConfig.Privileged | not' <<<"${inspect}" >/dev/null || die "it is privileged"
	jq -e '.HostConfig.Memory > 0 and .HostConfig.PidsLimit > 0' <<<"${inspect}" >/dev/null || die "it has no memory or process cap"
	[ -z "${go}" ] || jq -e '.Config.Env | index("GODEBUG=multipathtcp=0")' <<<"${inspect}" >/dev/null \
		|| die "a Go app without GODEBUG=multipathtcp=0"
	jq -e '[.HostConfig.PortBindings[]?] == [] and [.NetworkSettings.Ports[]? | values] == []' <<<"${inspect}" >/dev/null \
		|| die "it publishes $(jq -c .NetworkSettings.Ports <<<"${inspect}")"
	[ "$(jq '.NetworkSettings.Networks | length' <<<"${inspect}")" = 1 ] || die "it is on more than one network"
	network=$(jq -r '.NetworkSettings.Networks | keys[0]' <<<"${inspect}")
	jq -e --arg a "${alias}" '.NetworkSettings.Networks[].Aliases | index($a)' <<<"${inspect}" >/dev/null \
		|| die "${network} does not know it as ${alias}"
	[ "$(sudo docker network inspect -f '{{.Internal}}' "${network}")" = true ] || die "${network} reaches out"

	cgroup=/sys/fs/cgroup$(sudo cut -d: -f3 "/proc/$(jq -r .State.Pid <<<"${inspect}")/cgroup")
	peak=$(sudo cat "${cgroup}/memory.peak")
	max=$(sudo cat "${cgroup}/memory.max")
	kills=$(sudo sed -n 's/^oom_kill //p' "${cgroup}/memory.events")
	[ "${kills}" = 0 ] || die "${kills} of its processes were killed for memory"
	[ $((peak * 4)) -le $((max * 3)) ] \
		|| die "its memory peaked at $((peak / 1048576)) MiB, near its cap of $((max / 1048576)): raise the cap a tier"
	echo "admitted: at most $((peak / 1048576)) MiB of $((max / 1048576)), on ${network} alone, which reaches out nowhere"
}
