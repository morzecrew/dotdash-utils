#!/usr/bin/env bash
# The secrets that take a form a random value lacks: beszel's password_env
# line, the registry's htpasswd and dufs' config, whose passwords
# 60-registry.sh and 84-dufs.sh sign in with, kept in /rig for root alone.
# Nothing is printed.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
case "${SMOKE_PROJECT}" in
beszel)
	printf 'USER_PASSWORD=%s' "$(random)" | sudo morzer secret set password_env
	;;
registry)
	pass=$(random)
	(umask 077 && printf '%s' "${pass}" | sudo tee /rig/registry.password >/dev/null)
	sudo chmod 600 /rig/registry.password
	printf '%s' "${pass}" \
		| sudo docker run --rm -i --entrypoint htpasswd docker.io/library/httpd:2.4-alpine -niB smoke \
		| sudo morzer secret set htpasswd
	;;
dufs)
	pass=$(random)
	(umask 077 && printf '%s' "${pass}" | sudo tee /rig/dufs.password >/dev/null)
	sudo chmod 600 /rig/dufs.password
	printf 'auth:\n  - "smoke:%s@/:ro"\n' "$(printf '%s' "${pass}" | openssl passwd -6 -stdin)" \
		| sudo morzer secret set config
	;;
esac
