# What sync-proxy's hooks share: a request through a published port with the
# second login, which goes to curl on stdin, never on its command line.
# shellcheck shell=bash

# through <proxy-url> <url> [login|-]: curl's exit and the HTTP status.
through() {
	local rc=0 out login=${3-}
	[ -n "${login}" ] || login=$(sudo cat /rig/sync-proxy.login)
	if [ "${login}" = - ]; then
		out=$(curl -q --noproxy '' -s -o /dev/null -w '%{http_code}' --max-time 20 -x "$1" "$2") || rc=$?
	else
		out=$(printf 'proxy-user = "%s"\n' "${login}" |
			curl -q -K - --noproxy '' -s -o /dev/null -w '%{http_code}' --max-time 20 -x "$1" "$2") || rc=$?
	fi
	echo "${rc} ${out}"
}

# A secret's change restarts the proxy and returns before it is back: the
# image resolves the logins again before Xray starts.
wait_healthy() {
	for _ in $(seq 60); do
		[ "$(sudo docker inspect -f '{{.State.Health.Status}}' "$(service_container proxy 2>/dev/null)" 2>/dev/null)" = healthy ] && return 0
		sleep 1
	done
	die "the proxy is not healthy a minute after its restart"
}
