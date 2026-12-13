# Cover apps

A server's or relay's site (its `cover` parameter) can pass every visitor to
an app on the machine, so whoever opens the domain finds a live app in use
rather than a static page. These run the app's upstream image, unmodified,
pinned by tag and digest and moved by Renovate, so the crowd a site hides in
is every other install of that app on the internet.

| App | What a stranger finds | Memory |
| --- | --- | --- |
| [vaultwarden](vaultwarden.md) | a password manager's login page, with signups, invitations and the admin panel off | 64 MiB |
| [uptime-kuma](uptime-kuma.md) | a public status page; the dashboard asks for a password, and its first-run page is never served | 256 MiB |
| [beszel](beszel.md) | a server-monitoring login page; the account is made at the first start, never offered to a visitor | 64 MiB |
| [registry](registry.md) | a private container registry: an empty page, and a password prompt at `/v2/` | 64 MiB |
| [gotify](gotify.md) | a push-notification server's login page, its one account never upstream's default | 64 MiB |
| [cyberchef](cyberchef.md) | a data toolkit that works for anyone, in their browser, with no account | 32 MiB |
| [memos](memos.md) | a private note-taking app's sign-in page, its one account made before it serves | 64 MiB |
| [dufs](dufs.md) | a file server's password prompt at every path, its files read-only behind it | 32 MiB |

## Which app where

Use more than one across your machines, so no one app names them all.
Relays meet probes first:

- vaultwarden, beszel or memos on the relays devices enter by;
- registry, gotify or dufs on the relays behind them;
- uptime-kuma on the servers;
- cyberchef anywhere, a public tool among the login pages.

## The rules every app keeps

- **Upstream's image as published**, and its defaults, except what closes a
  first-run page, signups, anonymous access, update checks and outbound
  calls.
- **No first-run page is ever public**, and strangers see only what any
  install of the app shows them.
- **Its data is on a volume**, so the backup before an update holds it; an
  app that runs in the visitor's browser keeps none.
- **On the site's Docker network alone**, with no published port, read-only,
  with no capabilities.

Each page says what a stranger can reach, what the app calls out to, how to
pair it with the site in front, and how to install, update and remove it.
