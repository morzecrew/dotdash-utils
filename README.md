# dotdash-utils

Optional [morzer](https://github.com/morzecrew/morzer) bundles for a
[dotdash](https://github.com/morzecrew/dotdash) network: stock open-source web
apps to put behind a server's or relay's site, and the utilities its machines
lean on. Each is a bundle of its own, installed beside dotdash or on a machine
of its own.

**Documentation: <https://morzecrew.github.io/dotdash-utils/>**

## Cover apps

A server's or relay's site (its `cover` parameter) can pass every visitor to
an app on the machine, so whoever opens the domain finds a live app in use
rather than a static page. These run the app's upstream image, unmodified,
pinned by tag and digest and moved by Renovate, so the crowd a site hides in
is every other install of that app on the internet. Each app's page says what
a stranger can reach and what it calls out to.

| App | What a stranger finds |
| --- | --- |
| [vaultwarden](https://morzecrew.github.io/dotdash-utils/latest/cover-apps/vaultwarden/) | a password manager's login page, with signups, invitations and the admin panel off |
| [uptime-kuma](https://morzecrew.github.io/dotdash-utils/latest/cover-apps/uptime-kuma/) | a public status page; the dashboard asks for a password, and its first-run page is never served |
| [beszel](https://morzecrew.github.io/dotdash-utils/latest/cover-apps/beszel/) | a server-monitoring login page; the account is made at the first start, never offered to a visitor |
| [registry](https://morzecrew.github.io/dotdash-utils/latest/cover-apps/registry/) | a private container registry: an empty page, and a password prompt at `/v2/` |
| [gotify](https://morzecrew.github.io/dotdash-utils/latest/cover-apps/gotify/) | a push-notification server's login page, its one account never upstream's default |
| [cyberchef](https://morzecrew.github.io/dotdash-utils/latest/cover-apps/cyberchef/) | a data toolkit that works for anyone, in their browser, with no account |
| [dufs](https://morzecrew.github.io/dotdash-utils/latest/cover-apps/dufs/) | a file server's password prompt at every path, its files read-only behind it |

Use more than one across your machines, so no one app names them all: one
on the relays devices enter by, another on the relays behind them, another
on the servers. Every app keeps these rules:

- **Upstream's image as published**, and its defaults, except what closes a
  first-run page, signups, anonymous access, update checks and outbound
  calls.
- **No first-run page is ever public.**
- **Its data is on a volume**, so the backup before an update holds it; an
  app that runs in the visitor's browser keeps none.
- **On the site's Docker network alone**, with no published port, read-only,
  with no capabilities.

## Utilities

| Bundle | What it does |
| --- | --- |
| [acme-dns](https://morzecrew.github.io/dotdash-utils/latest/utils/acme-dns/) | an acme-dns server, which answers the DNS-01 checks of the wildcard certificates dotdash servers and relays take |
| [sync-proxy](https://morzecrew.github.io/dotdash-utils/latest/utils/sync-proxy/) | an HTTP and SOCKS5 proxy for morzer's targets, sync and backups, so the store sees one address rather than each machine's; a login per machine reaches the names you list on port 443, and nothing else |
| [privacy-check](https://morzecrew.github.io/dotdash-utils/latest/utils/privacy-check/) | a page that shows a browser what a site learns of its location: the address per family and where it seems to be, beside the browser's own timezone and languages, kept nowhere |

## Installing one

Every bundle needs morzer 0.17.1 or later, sync-proxy and privacy-check
0.18.0, cyberchef 0.20.0, and a cover app needs dotdash 0.16.0 or later in
front of it, or dotdash-relay 0.29 or later (0.16.0 to 0.28 with `own-site`), whose site
creates the network the app joins. Each bundle's page has its own steps; they all start with:

```sh
sudo morzer init --release oci://ghcr.io/morzecrew/dotdash-utils/<bundle>:stable …
```

With two installations on one machine, every morzer command names the one it
means with `--product`, and `sudo morzer shell <bundle>` opens a shell where
commands mean that one.

## Releases

Every bundle is `ghcr.io/morzecrew/dotdash-utils/<bundle>`: `:stable` and
`:X.Y.Z` are releases, signed with the release key, all from one tag and one
[changelog](CHANGELOG.md); `:main` follows `main`, signed with the dev key.
`morzer init` trusts the key a release ships; `--signing-key <key>` checks even
the first release against one of these minisign public keys:

| Key | Public key |
| --- | --- |
| release | `RWSc4Z3yGM6GS2C7s6JlT/9eBdPUGJ/S+64ukBPsHAcsevgt4Y3WxL11` |
| dev | `RWSSjPSR8UHhYJ2O4Sha76YP7CAJuPDKU+9qf3c1cTncbHotk4rZTSQW` |

## Layout

```
cover-apps/<app>/bundle     a cover app's bundle
utils/<bundle>/bundle       a utility's bundle
.github/smoke.d             what the rig checks after installing each cover app
.github/acme-dns-smoke.d    and acme-dns
.github/sync-proxy-smoke.d  and sync-proxy
.github/privacy-check-smoke.d
                            and privacy-check, whose page's own tests are
                            utils/privacy-check/tests (Playwright)
pages/                      the docs site, each bundle's page among them
                            (`cd pages && uv run zensical serve`)
```

Check a bundle change with `morzer release verify --render-check <dir>/bundle`.

## Licence

MIT — see [LICENSE](LICENSE).
