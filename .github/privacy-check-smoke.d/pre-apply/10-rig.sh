#!/usr/bin/env bash
# What a machine has and a rig does not: addresses a visitor comes from, and
# DB-IP's monthly file. The rig gets 203.0.113.42 and 2001:db8:a::42 on a
# dummy link, for the hooks to ask /where from as a visitor; and 198.51.100.80,
# where fixture.mmdb is served as this month's file, at the geoip_url the
# rig's init sets. The fixture is platform-images' geoip test database
# (images/geoip/src/testdata/fixture.mmdb at 0a006b7): documentation networks
# only, 203.0.113.0/24 in XA and 2001:db8:a::/48 at Troll, in AQ.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh

sudo sysctl -qw net.ipv6.conf.all.disable_ipv6=0 net.ipv6.conf.default.disable_ipv6=0 net.ipv6.conf.lo.disable_ipv6=0
sudo ip link add pc0 type dummy 2>/dev/null || true
sudo ip link set pc0 up
for a in 203.0.113.42/32 198.51.100.80/32 2001:db8:a::42/128; do
	sudo ip addr replace "${a}" dev pc0
done
# Out of tentative before Caddy or curl binds to it.
for _ in $(seq 30); do
	ip -6 addr show dev pc0 | grep -q tentative || break
	sleep 1
done

free=/rig/privacy-check/free
sudo mkdir -p "${free}"
gzip -c "${SMOKE_HOOKS}/fixture.mmdb" | sudo tee "${free}/dbip-city-lite-$(date -u +%Y-%m).mmdb.gz" >/dev/null
if ! sudo docker container inspect privacy-check-fixture >/dev/null 2>&1; then
	caddy=$(sudo docker images --digests --format '{{.Repository}}@{{.Digest}}' | grep -m1 '/caddy-acmedns@') ||
		die "no Caddy image in the rig to serve the fixture with"
	sudo docker run -d --name privacy-check-fixture --network host -v "${free}:/srv:ro" "${caddy}" \
		caddy file-server --root /srv --listen 198.51.100.80:8099 >/dev/null
fi
for _ in $(seq 30); do
	curl -q --noproxy '*' -fsS -o /dev/null --max-time 5 "http://198.51.100.80:8099/dbip-city-lite-$(date -u +%Y-%m).mmdb.gz" && break
	sleep 1
done
curl -q --noproxy '*' -fsS -o /dev/null --max-time 5 "http://198.51.100.80:8099/dbip-city-lite-$(date -u +%Y-%m).mmdb.gz" ||
	die "the fixture is not served on 198.51.100.80:8099"
echo "the rig has a visitor's addresses on both families, and the fixture as this month's database"
