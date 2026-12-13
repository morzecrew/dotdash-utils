# Spec 0001 — Browser privacy checker

- **Status:** ✅ Complete. P1 (the geoip lookup image, platform-images #252, 0.1.1 in #253) and P2 (the privacy-check bundle and page, #42) shipped 2026-12-13.
- **Scope:** A new utility bundle, `privacy-check`, that serves a page on
  its own domain showing what a desktop browser gives a site about its
  location: the address each request arrives from per family, a GeoIP
  estimate of its region and timezone, and the browser's own timezone,
  languages and permissions, compared. It works for any browser behind any
  client, with no dotdash account. Touches a new `utils/privacy-check/`
  bundle, a GeoIP lookup image in platform-images, and the docs. Contract
  changes: a new bundle. Not in scope: DNS resolver tests, WebRTC through a
  STUN server, the native client's report (dotdash spec 0010), and any
  upload or retention of what the page observes.
- **Related:** [acme-dns bundle](../../../utils/acme-dns/bundle/manifest.yaml),
  dotdash spec 0010, dotdash `pages/docs/operate/leaks.md`,
  [DB-IP Lite](https://db-ip.com/db/lite.php) (CC BY 4.0)

---

## 1. Summary

The operator installs `privacy-check` on a machine with a domain of its own.
Opening it in a browser shows the IPv4 and IPv6 addresses the page's
requests came from, the estimated country, region, city and timezone of
each, and beside them the browser's timezone, UTC offset and languages, and
whether they keep the same clock as the exit's region. The browser's
details are compared in the browser and never sent; the server answers each
request with what it saw of that request and keeps nothing.

## 2. Motivation

- Sites read the exit's address and the browser's `Intl` timezone and
  `navigator.languages`; a mismatch is the cheapest location signal there
  is (dotdash leaks.md).
- Public checkers (browserleaks, ipleak) answer this, but a third party
  then sees the exit, the browser's details and that the user is checking.
- A desktop user behind a third-party client, or a browser with split
  rules, can only learn what that browser does by asking from that browser.

## 3. Current state

- dotdash-utils ships utilities as morzer bundles under
  `utils/<name>/bundle/`, with images pinned from platform-images
  (acme-dns: platform-images' acme-dns and caddy-acmedns images).
- dotdash's leaks.md names extensions that match a browser's timezone and
  geolocation to the exit, and has no way to check the result.
- No dotdash or dotdash-utils component reads GeoIP data; the dotdash
  server asks ipinfo.io for its exit's country over plain HTTP.

## 4. Goals / Non-goals

**Goals**

- A page that tells, for the browser it runs in, what each request's
  address and its estimated region and timezone are, and how the browser's
  timezone and languages compare.
- No third party: first-party assets only, GeoIP answered on the machine.
- Nothing kept: no logs of addresses, no cookies, no stored results.

**Non-goals**

- An anonymity score, or calling a browser leak-free.
- Mobile browsers' specifics; they get the same page, untested.
- Fingerprinting beyond location (canvas, fonts, hardware).

## 5. Design

### 5.1 Names and requests

Three names on the operator's domain: the page's (`check.example.com`,
A and AAAA), and `v4.` and `v6.` under it with only an A or only an AAAA
record. The page asks `https://v4.<name>/where` and `https://v6.<name>/where`
(CORS for the page's origin only). Each answers with that request:

```json
{"where": 1, "address": "203.0.113.42", "family": 4,
 "accept_language": "en-US,en;q=0.9",
 "estimated": {"country": "DE", "region": "Hesse", "city": "Frankfurt am Main",
               "timezone": "Europe/Berlin", "source": "DB-IP Lite 2026-12"}}
```

A family that doesn't answer is "not observed", not "absent".

### 5.2 The page

Static HTML, CSS and JavaScript served by Caddy, with
`Content-Security-Policy: default-src 'self'; connect-src 'self' https://v4.<name> https://v6.<name>`,
no cookies, no third-party request. In the browser: `Intl` timezone and the
current UTC offset, `navigator.languages`, and the Geolocation permission's
state through the Permissions API, never asking for a position. The clock
comparison is spec 0010's: same clock, same now, different, unknown, mixed.
WebRTC's local candidates, with no STUN server, only after the user asks.
The page shows DB-IP's attribution, as its licence requires.

### 5.3 GeoIP

DB-IP's IP to City Lite database (CC BY 4.0), monthly. Its records carry a
country, region, city and coordinates, no timezone: the estimated timezone
is the zone in tzdata's `zone1970.tab` for that country whose coordinates
lie nearest, or the country's only zone. The lookup runs on the machine
(rows 6 and 7 settle where and how the file arrives).

### 5.4 Retention

Caddy's access log off for every name; the lookup logs nothing per request.
The bundle's docs name what still sees requests: the hosting provider's
network, and the TLS certificate's transparency log for the names.

## 6. Tests

- The lookup: fixtures from a small MMDB built in the test, both families,
  an address with no record, a country with several zones.
- Bundle smoke: install on the rig with a self-signed issuer, ask both
  `where` names, check the JSON and that Caddy wrote no access log line.
- The page: a Playwright run in Chromium and Firefox on Linux with a fixed
  timezone, checking the comparison, and that no request leaves the page's
  names.

## 7. Out of scope

- DNS resolver checks: they need a wildcard zone answering from the
  machine; a later spec.
- WebRTC through STUN: it sends the browser to a third party, or needs a
  TURN/STUN server in the bundle.
- dotdash's native client: its own report is dotdash spec 0010.

## 8. Risks

- **The machine sees who checks.** Accepted and documented: it is the
  operator's; it keeps no log, but its network does see connections.
- **DB-IP Lite is coarse.** Every estimate says estimated and its source
  month.
- **The `v6.` name on a machine with no IPv6** shows not observed, which the
  page explains rather than calling IPv6 blocked.

## 9. Decisions

The decision rows are in [decisions.yaml](decisions.yaml).

## 10. Phasing

- **P1 — The lookup.** The GeoIP lookup image in platform-images (rows 6,
  7, 8), with its tests.
- **P2 — The bundle and page.** `utils/privacy-check/`, the page, the smoke
  and Playwright checks, docs, and a link from dotdash's leaks.md.
