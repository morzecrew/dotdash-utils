#!/usr/bin/env bash
# The network of the site in front, which a bundle here joins and never
# creates: on a machine the site's own bundle made it first.
set -euo pipefail
for network in dotdash_edge dotdash-relay_edge; do
	docker network inspect "${network}" >/dev/null 2>&1 || docker network create "${network}" >/dev/null
done
echo "the sites' networks are there"
