#!/bin/sh
# This machine's facts, one line of JSON, for the manager it follows: morzer
# runs it after every change (manifest `published`). The zone, its nameserver
# and address, how the API is served, and whether the register_token secret
# is set, so the manager registers through it: blank counts as unset, as
# Caddy reads it. Never the token itself.
set -eu
token=false
grep -q '[^[:space:]]' /run/secrets/register_token && token=true
printf '{"zone": "%s", "nameserver": "%s", "address": "%s", "api_tls": "%s", "token": %s}\n' \
  "$ZONE" "$NAMESERVER" "$ADDRESS" "$API_TLS" "$token"
