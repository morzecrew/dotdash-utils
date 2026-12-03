#!/usr/bin/env bash
# The socks-only profile publishes the SOCKS5 proxy alone: the HTTP port is
# closed, the check task checks SOCKS5 alone and passes. Back to both after.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
# shellcheck source=/dev/null
. /rig/smoke.d/lib.bash

sudo morzer config set installation.profile=socks-only >/dev/null || die "could not set the socks-only profile"
read -r rc _ <<<"$(through http://127.0.0.1:3128 https://example.com/)"
[ "${rc}" = 7 ] || die "the HTTP port still answers under socks-only (curl exit ${rc})"
read -r rc _ <<<"$(through socks5h://127.0.0.1:1080 https://example.com/)"
[ "${rc}" = 0 ] || die "the SOCKS5 proxy does not go through under socks-only (curl exit ${rc})"
out=$(sudo morzer task run check --output 2>&1) || die "the check task failed under socks-only: ${out}"
! grep -qF 'http (CONNECT)' <<<"${out}" || die "the check task checked the HTTP proxy under socks-only: ${out}"
sudo morzer config unset installation.profile >/dev/null || die "could not unset the profile"
read -r rc _ <<<"$(through http://127.0.0.1:3128 https://example.com/)"
[ "${rc}" = 0 ] || die "the HTTP proxy does not go through once both are back (curl exit ${rc})"
echo "30-profile.sh: socks-only publishes the SOCKS5 proxy alone, and both come back without it"
