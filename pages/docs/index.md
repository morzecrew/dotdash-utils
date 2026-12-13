# dotdash-utils

Optional [morzer](https://github.com/morzecrew/morzer) bundles for a
[dotdash](https://morzecrew.github.io/dotdash/) network, each installed beside
dotdash or on a machine of its own:

- **[Cover apps](cover-apps/index.md):** stock open-source web apps to put
  behind a server's or relay's site, so whoever opens the domain finds a live
  app in use, the same as every other install of it on the internet.
- **[Utilities](utils/acme-dns.md):** what dotdash's machines lean on, such as
  an acme-dns server for their wildcard certificates, a proxy for morzer's
  sync and backups, and a page that shows a browser what a site learns of
  its location.

## What every machine needs

Docker ≥ 28 with Compose ≥ 2.35, `sops`, `age`, and morzer ≥ 0.17.1 (0.18.0
for sync-proxy and privacy-check, 0.20.0 for cyberchef), as on
[every dotdash machine](https://morzecrew.github.io/dotdash/latest/#what-every-machine-needs).
A cover app also needs dotdash 0.16.0 or later in front of it, or
dotdash-relay 0.29 or later (0.16.0 to 0.28 with the `own-site` profile): its
site creates the Docker network the app joins.

Every bundle installs from `ghcr.io/morzecrew/dotdash-utils/<bundle>`:

```sh
sudo morzer init --release oci://ghcr.io/morzecrew/dotdash-utils/<bundle>:stable …
```

With two installations on one machine, every morzer command names the one it
means with `--product`, and `sudo morzer shell <bundle>` opens a shell where
commands mean that one.
