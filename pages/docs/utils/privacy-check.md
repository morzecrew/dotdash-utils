# privacy-check

A page that shows a browser what a site learns of its location: the address
each of its requests comes from, over IPv4 and over IPv6, where that address
seems to be, and beside it the browser's own timezone, languages and
Geolocation permission. Open it from the browser you want to check, behind
whatever client that browser uses. It needs no dotdash account and holds no
dotdash secret.

A public checker answers the same question, but it then sees the exit, the
browser and that someone is checking. This one runs on a machine of yours:
the browser compares its own details itself and sends them nowhere, and the
machine keeps no log of who checked.

It runs Caddy and the
[geoip](https://github.com/morzecrew/platform-images/tree/main/images/geoip)
lookup from platform-images, pinned by tag and digest. The estimates come
from DB-IP's [IP to City Lite](https://db-ip.com/db/lite.php) database, which
the lookup fetches once a month.

## Install

Give it a machine where port 443 is free, as Caddy binds it on the host
itself: not a dotdash server or relay, whose site holds 443. Its name goes
under a domain of its own, such as `check.example.com`.

1. **Firewall:** open 443/tcp, over IPv6 too when the machine has it, and
   install Docker and morzer as on
   [every dotdash machine](https://morzecrew.github.io/dotdash/latest/#what-every-machine-needs).
2. **DNS,** before the first `apply`:

    ```text
    check.example.com.     A     <its IPv4 address>
    check.example.com.     AAAA  <its IPv6 address>
    v4.check.example.com.  A     <its IPv4 address>
    v6.check.example.com.  AAAA  <its IPv6 address>
    ```

    `v4.` and `v6.` hold one family each, and nothing else: a browser then
    reaches each over that family alone, which is how the page tells the two
    apart. On a machine without IPv6, leave out both `AAAA` records, and the
    page shows IPv6 as not observed.

3. **Install:**

    ```sh
    sudo morzer init --release oci://ghcr.io/morzecrew/dotdash-utils/privacy-check:stable \
      --domain check.example.com --recovery-recipient age1…
    sudo morzer apply
    ```

    `apply` waits until Caddy holds the certificates for `check.example.com`
    and `v4.check.example.com`. It takes them from Let's Encrypt over
    TLS-ALPN-01, on port 443 itself, so `apply` succeeds only once the
    records resolve and 443 is reachable from the internet. `v6.`'s comes
    once the machine is reachable over IPv6; `apply` never waits for it. Port
    80 is never used.

4. **Open** `https://check.example.com` in the browser you want to check.

`init` prints the release's signing key and trusts it from then on. To check
even this first release, add `--signing-key` with the release key
[this repository publishes](../reference/releases.md).

The lookup listens on `127.0.0.1:8643`, where Caddy reaches it, so that port
must be free too.

## Parameters

Set one with `sudo morzer config set <name>=<value>`.

| Name | Default | |
| --- | --- | --- |
| `tls` | `letsencrypt` | `letsencrypt`: certificates for the three names from Let's Encrypt over TLS-ALPN-01, on 443 itself; `internal`: from Caddy's own CA, which no browser trusts, for a test machine only |
| `geoip_url` | `https://download.db-ip.com/free/` | where the lookup fetches DB-IP's database each month, as `dbip-city-lite-YYYY-MM.mmdb.gz`: DB-IP's, or a mirror of it |
| `geoip_proxy` | empty | an HTTP proxy the monthly fetch goes through, such as `http://proxy.example.org:3128`; empty, the fetch goes direct |

## What the page shows

For each family, IPv4 and IPv6:

- **The address** the request came from, as every site sees it.
- **The estimated country, region, city and timezone,** each labelled with
  the database's month, `DB-IP Lite YYYY-MM`. DB-IP's records hold no
  timezone, so the lookup takes the zone nearest the record in its country.
  That zone can be named for a neighbour's city that keeps the same clock.
- **Its clock against the browser's:**
    - **same clock:** the two zones give the same UTC offset now and at every
      hour of the next year;
    - **same now:** they agree today but not all year, as their daylight
      saving differs;
    - **different:** a site can tell the browser does not keep the
      address's time;
    - **unknown:** there is no estimate, no timezone in it, or the browser
      does not know the zone.
- **Not observed,** when that family does not answer. The browser, its
  network or its exit may have no route over that family, something may have
  stopped the request, or this machine may have no address of that family
  for the name. It is not proof the family is absent.

**Mixed,** under both, says the IPv4 and IPv6 addresses do not keep the same
clock: a site that sees both can tell they seem to be in different places.

For the browser: its timezone and UTC offset now, its languages as
JavaScript reads them, `Accept-Language` as every request sends it, and the
state of its Geolocation permission. The page never asks for a position: the
state is what any site can read without asking.

**WebRTC,** only when you press its button: the local addresses WebRTC gives
the page, gathered with no STUN server, so nothing leaves the browser. A
random `.local` name means the browser hides the local address. What WebRTC
gives a page through a STUN server is in dotdash's
[What a device can leak](https://morzecrew.github.io/dotdash/latest/operate/leaks/#webrtc).

## What it keeps, and who still sees

- **Nothing per visit.** Caddy writes no access log, and no line of its log
  holds a request. The lookup logs nothing per request. The page sets no
  cookie and loads nothing from anywhere else.
- **The browser's details stay in the browser.** The page's only requests
  are for its own files and a `GET /where` to `v4.` and `v6.`, with no query
  and no body. Each answers with the address it saw and the
  `Accept-Language` the browser sent, which every site sees anyway.
- **The network still sees connections.** The machine's network, like any
  host's, sees every connection to it.
- **The names are public.** Each certificate goes into the public
  certificate transparency logs, so anyone can learn the three names exist.
- **Once a month** the machine fetches DB-IP's database from `geoip_url`,
  through `geoip_proxy` when it is set. When a fetch fails, the lookup keeps
  answering from the month it holds, and each estimate names that month.

## Health

`doctor` and each `apply` pass while the lookup answers, and Caddy answers
the page and `v4.`'s `/where` under their certificates. morzer's backups hold
Caddy's certificates and its ACME account; the lookup's database is left out
and fetched again.

## The estimates' licence

DB-IP's IP to City Lite database is licensed
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The page credits
it with "IP Geolocation by DB-IP", linking to <https://db-ip.com>.
