# acme-dns

An acme-dns server, v2.0.2 with the fix that renews its own API certificate
while it runs, answering the DNS-01 checks of the wildcard certificates
dotdash servers and relays take, with Caddy in front of its API.

Caddy holds the API's certificate, taken from Let's Encrypt over TLS-ALPN-01
on port 443 itself, so 443 must stay reachable from the internet, as it
already must for /update; port 80 is never used. The update needs nothing
else of you: registrations and registration=true work as before, and the new
register_token secret, which dotdash's manager sets when it follows this
machine, lets /register through while registration is off.
