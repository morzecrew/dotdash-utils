#!/bin/sh
# The check task: from inside the project's network, as a machine reaches a
# published port, through each proxy the profile publishes:
#
#   - a request without a login is refused: 407, or no SOCKS5 method;
#   - with a login, a name off destinations and a private address are
#     refused: the 403 the refusal answers with;
#   - each exact name destinations lists completes a TLS handshake through
#     it, when the name is reachable from this machine; otherwise it says why
#     not, and that is no failure.
#
# The login is the users secret's first, sent to curl on stdin, never on its
# command line, and never printed. Exits 1 when anything that must be
# refused is not.
#
# probe's "<exit> <status>" is split into $1 and $2 on purpose.
# shellcheck disable=SC2046
set -eu

first=$(awk '!/^[[:space:]]*(#|$)/ { print $1; exit }' /run/secrets/users)
[ -n "${first}" ] || { echo "the users secret lists no login" >&2; exit 1; }
# A curl config line: a password may hold " and \, which it unescapes.
login=$(printf '%s' "${first}" | sed 's/[\\"]/\\&/g')
port=$(printf '%s' "${PORTS%%,*}" | sed 's/-.*//; s/[[:space:]]//g')
failed=0

# probe <proxy> <login|-> <url>: "<curl exit> <HTTP status>", 000 for none.
probe() {
	if [ "$2" = - ]; then
		set -- curl -q -s -o /dev/null -w '%{http_code}' --max-time 20 -x "$1" "$3"
		out=$("$@") && rc=0 || rc=$?
	else
		set -- curl -q -K - -s -o /dev/null -w '%{http_code}' --max-time 20 -x "$1" "$3"
		out=$(printf 'proxy-user = "%s"\n' "${login}" | "$@") && rc=0 || rc=$?
	fi
	echo "${rc} ${out}"
}

ok() { echo "ok    ${name}: $*"; }
fail() {
	echo "FAIL  ${name}: $*"
	failed=1
}
skip() { echo "skip  ${name}: $*"; }

for proxy in ${PROXIES}; do
	case ${proxy} in
	http) url=http://proxy:3128 name="http (CONNECT)" ;;
	socks) url=socks5h://proxy:1080 name="socks5" ;;
	*) continue ;;
	esac

	set -- $(probe "${url}" - "http://refused.sync-proxy.invalid:${port}/")
	case ${proxy}:$1:$2 in
	http:0:407) ok "a request without a login is refused (407)" ;;
	socks:97:000) ok "a request without a login is refused (no SOCKS5 method without one)" ;;
	*) fail "a request without a login is not refused (curl exit $1, status $2)" ;;
	esac
	if [ "${proxy}" = socks ]; then
		# Xray's SOCKS5 port takes HTTP proxy requests too, under the same logins.
		set -- $(probe http://proxy:1080 - "http://refused.sync-proxy.invalid:${port}/")
		if [ "$1:$2" = 0:407 ]; then
			ok "an HTTP request to it without a login is refused (407)"
		else
			fail "an HTTP request to it without a login is not refused (curl exit $1, status $2)"
		fi
	fi

	set -- $(probe "${url}" "${login}" "http://refused.sync-proxy.invalid:${port}/")
	if [ "$2" = 403 ]; then
		ok "a name off destinations is refused"
	else
		fail "a name off destinations is not refused (curl exit $1, status $2)"
	fi

	for ip in 169.254.169.254 127.0.0.1 10.0.0.1; do
		set -- $(probe "${url}" "${login}" "http://${ip}:${port}/")
		if [ "$2" = 403 ]; then
			ok "a private address, ${ip}, is refused"
		else
			fail "a private address, ${ip}, is not refused (curl exit $1, status $2)"
		fi
	done

	tried=0
	for dest in $(printf '%s\n' "${DESTINATIONS}" | sed 's/#.*//' | tr 'A-Z,' 'a-z '); do
		case ${dest} in \*.*) continue ;; esac
		tried=1
		set -- $(probe "${url}" "${login}" "https://${dest}:${port}/")
		if [ "$1" = 0 ]; then
			ok "${dest}:${port} completes its TLS handshake through it"
			continue
		fi
		set -- "$1" $(probe "${url}" "${login}" "http://${dest}:${port}/")
		if [ "$3" = 403 ]; then
			if [ "${ALLOW_FROM}" = any ]; then
				skip "${dest}:${port} is refused: a private address is among those it resolves to"
			else
				skip "${dest}:${port} is refused: this container's address is outside allow_from, or the name resolves to a private address"
			fi
		else
			skip "${dest}:${port} did not complete a TLS handshake through it (curl exit $1): unreachable from this machine, or not serving TLS there"
		fi
	done
	[ "${tried}" = 1 ] || skip "destinations lists wildcards alone, so no name's handshake is tried"
done

if [ "${failed}" = 1 ]; then
	echo "something that must be refused got through: check destinations, allow_from and the users secret" >&2
	exit 1
fi
echo "everything that must be refused is"
