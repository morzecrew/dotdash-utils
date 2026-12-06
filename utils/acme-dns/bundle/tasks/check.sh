#!/bin/sh
# The containers' health checks. acme-dns's: the zone answers over DNS, and
# the API on its own port, which only the project's network reaches. Caddy's,
# with `api`: the API through Caddy, by the zone's name, Caddy's alias on the
# project's network, under its certificate (plain HTTP with api_tls=none).
set -eu
if [ "${1:-}" = api ]; then
  url=https://$ZONE
  [ "$API_TLS" = none ] && url=http://$ZONE:443
  exec wget -q -O /dev/null "$url/health"
fi
nslookup -type=soa "$ZONE" 127.0.0.1 >/dev/null
wget -q -O /dev/null http://127.0.0.1:8080/health
