# privacy-check

A page that shows a browser what a site learns of its location: the address
each request comes from, over IPv4 and IPv6, and where DB-IP Lite estimates
it is, beside the browser's own timezone, languages and Geolocation
permission. The browser's details are compared in the browser and never
sent, and the machine keeps no log of who checked.

It needs a domain with three names pointing at this machine, and port 443
free and reachable from the internet. Caddy takes their certificates from
Let's Encrypt over TLS-ALPN-01, on 443 itself. The lookup fetches DB-IP's
database once a month.
