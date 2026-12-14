# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.7.0] - 2026-12-14

### Changed

- **uptime-kuma**, **gotify**, **memos**, **beszel**: a release that keeps the app's image installs unattended where the machine allows it; one that moves it waits for `morzer update`, and `rollback` from it refuses, naming the backup to restore. An update needs gotify 0.4.1 or uptime-kuma 0.1.2 installed first.

## [0.6.0] - 2026-12-13

### Added

- **cyberchef**: a new cover app, GCHQ's CyberChef as published, a data toolkit that works for anyone in their browser, with no account. Nothing a visitor does reaches the machine, which keeps nothing; it needs morzer 0.20.0 or later.

- **memos**: a new cover app, Memos as published, a private note-taking app whose sign-in page is what a visitor finds. Its one account, admin, is made from a secret before it serves, and registration is off.

- **dufs**: a new cover app, Dufs as published, a file server that asks every visitor for a password and serves its own volume read-only. Its logins come from a secret, as upstream's default is none.

## [0.5.0] - 2026-12-13

### Added

- **privacy-check**: a new bundle, a page on a domain of yours that shows a browser what a site learns of its location: the address per family, where DB-IP Lite estimates it is, and whether that keeps the browser's clock. The browser's details stay in it, and nothing is logged.

## [0.4.1] - 2026-12-12

### Fixed

- **acme-dns**: Caddy no longer turns unhealthy after about an hour, with `docker exec` failing on "procReady not received". Each health check left a finished process behind until the container reached its process limit; an init now clears them.

## [0.4.0] - 2026-12-06

### Added

- **acme-dns**: dotdash's manager can follow an acme-dns machine and register parents itself. A request to `/register` that bears the new `register_token` secret goes through while `registration` is off, and the `facts` task tells the manager the zone and whether the token is set.

### Changed

- **acme-dns**: Caddy serves the API on port 443 and takes its certificate from Let's Encrypt over TLS-ALPN-01, on 443 itself, which must stay reachable from the internet. acme-dns's own API is no longer published. Registrations and `registration=true` work as before.

## [0.3.1] - 2026-12-03

### Changed

- **sync-proxy**: `destinations` is a text parameter: one name per line, with `#` comments, set with `morzer config edit destinations`. A comma-separated value, as 0.3.0 took, still works.

### Fixed

- **sync-proxy**: backups, the one before an update included, are no longer refused with "the backup captured nothing": the bundle declares it keeps no data. Needs morzer 0.20.0 or later. Updating from 0.3.0 needs `--skip-backup --force` once, as 0.3.0's own backup is still refused.

## [0.3.0] - 2026-12-03

### Added

- **sync-proxy**: a new bundle, an HTTP (CONNECT) and SOCKS5 proxy for morzer's sync and backup targets, so the store sees one address rather than each machine's. Each machine's login reaches only the names `destinations` lists, on port 443, never a private address; `check` shows what it refuses.

## [0.2.0] - 2026-12-03

### Added

- **acme-dns**: `register --hint` registers dotdash's sync hint, a name the manager changes after each publish and machines read before they fetch, and prints the JSON the manager takes, with no CNAME to add.

## [0.1.2] - 2026-12-01

### Fixed

- **acme-dns**: it never renewed its own API certificate while it ran. Every renewal check failed with `has nil cache`, and only a restart renewed it, so the API, and every certificate taken through it, would have stopped once that certificate expired. It runs v2.0.2 with upstream's unreleased fix now.

## [0.1.1] - 2026-11-29

### Security

- **beszel**, **gotify**, **registry**, **acme-dns**: their Go programs listened with Multipath TCP, as Go 1.24+ does by default; acme-dns on its published 53/tcp and 443. On a kernel without the October 2026 fix, an IPv4 MPTCP listener can be taken over remotely. They listen with plain TCP now.

## [0.1.0] - 2026-11-28

### Added

- **vaultwarden**: Vaultwarden as published, behind a server's or relay's site, showing strangers only its login page. Signups, invitations, the admin panel and icon downloads are off, so it calls out to nothing, and its login limit counts the visitor the site names.

- **uptime-kuma**: Uptime Kuma 2 as published, a public status page of the monitors you list, with a dashboard behind the `admin_password` secret. Its first-run page is never served: setup runs on a loopback-only copy before the site reaches it, with the update check off.

- **beszel**: the Beszel hub as published, showing strangers only its login page. Its account is made at the first start from `email` and the `password_env` secret, and a check before every start refuses a malformed one, so no visitor is ever offered the account.

- **registry**: the CNCF Distribution registry as published, a password prompt at `/v2/` from the `htpasswd` secret, showing no version. Before its first start it holds the image `image` names, one layer of random bytes, so each install differs and its backups hold something.

- **gotify**: Gotify as published, showing strangers only its login page. Its `admin` account takes the `admin_password` secret, never upstream's `admin`, registration is off, and it calls out to nothing.

- **acme-dns**: an acme-dns server for the DNS-01 checks of dotdash's wildcard certificates, taking new registrations only while `registration` is on. An install of `dotdash-acme-dns` moves here with its registrations, once it trusts this repository's key.

[Unreleased]: https://github.com/morzecrew/dotdash-utils/compare/v0.7.0...HEAD
[0.7.0]: https://github.com/morzecrew/dotdash-utils/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/morzecrew/dotdash-utils/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/morzecrew/dotdash-utils/compare/v0.4.1...v0.5.0
[0.4.1]: https://github.com/morzecrew/dotdash-utils/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/morzecrew/dotdash-utils/compare/v0.3.1...v0.4.0
[0.3.1]: https://github.com/morzecrew/dotdash-utils/compare/v0.3.0...v0.3.1
[0.3.0]: https://github.com/morzecrew/dotdash-utils/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/morzecrew/dotdash-utils/compare/v0.1.2...v0.2.0
[0.1.2]: https://github.com/morzecrew/dotdash-utils/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/morzecrew/dotdash-utils/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/morzecrew/dotdash-utils/compare/v0.0.0...v0.1.0
