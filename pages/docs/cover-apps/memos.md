# memos

[Memos](https://github.com/usememos/memos), the self-hosted note-taking app,
as its project publishes it, for a dotdash relay's or server's site.
Visitors and probes that open the domain find its sign-in page, as on any
install its people keep private.

Nothing of this repository is in it: the image is upstream's, unmodified,
pinned by tag and digest in [bundle/manifest.yaml](https://github.com/morzecrew/dotdash-utils/blob/main/cover-apps/memos/bundle/manifest.yaml),
with upstream's look. Renovate proposes each new upstream release. The bundle
declares only what makes its one account and closes it to strangers, and
joins the site's network.

It used about 25 MiB of memory idle and at most 38 MiB on a test machine
while an account signed in, wrote a memo and a browser opened the sign-in
page (limit 64 MiB), keeps a SQLite file in its volume, and runs on amd64
and arm64. The image is 99 MB unpacked.

## The account

A fresh Memos offers its first visitor a page that makes them its admin.
Here that page never shows: Memos applies the bundle's
[declared configuration](https://github.com/morzecrew/dotdash-utils/blob/main/cover-apps/memos/bundle/config/instance.json)
as it starts, before it serves, and it makes the account `admin` with the
`admin_password` secret as its password. To change the password later, sign
in and change it in the app: a new `admin_password` changes nothing once the
account exists. Installed from the dotdash manager, the password is made for
that install and never shown, so nobody signs in at all.

The same file keeps the instance private, turns registration off and keeps
attachments on the machine. Memos refuses to change what the file declares
through the app, so those stay as they are.

The container runs as 10001, the user upstream's image drops to after
starting as root, so it needs no capability.

## What a stranger can reach

- **The sign-in page**, at `/`, titled "Memos", as on any install. The app's
  other paths serve the same page, whatever the method, and its sign-up and
  first-run pages turn to sign-in, saying new accounts are disabled.
- What every install answers anyone: `/api/instance/profile` (the version,
  its commit, that the instance is private) and `/healthz`, the general
  settings and the sign-in providers (none). Those name the version, so keep
  it current ([below](#updating)).
- **No memo**: memos, users, attachments and link previews answer 401, a
  memo marked public included.
- **A share link, if you make one**: a memo's creator can share it, and the
  link opens that memo with no sign-in, as on any install; Memos has no
  switch for it. Deleting the link ends it.
- **No registration and no write**: registration answers 403, and the API's
  other writes 401, or 501 where it has no such method.
- **No limit on sign-in tries**, as upstream has none: the password's length
  is what holds. Make it long and random.

## What it calls out to

Nothing: on a test machine it sent nothing in four minutes, and its sign-in
page loads from the domain alone. A signed-in account can make it fetch a
link's preview, add webhooks, or set up mail or an AI provider; none is set,
and with registration off only `admin` could.

## Pair it with a relay

Every relay has a site, on dotdash relay 0.29 or later (0.28 needed the
`own-site` profile): a Caddy on the Docker network `dotdash-relay_edge`,
which serves the relay's domain. memos joins that network as `memos`, so the
relay's `cover` parameter points at `http://memos:5230`. Caddy then passes
the app every request except subscriptions, XHTTP and your own files in
`/srv/dotdash-relay`, which take precedence over the app: keep that
directory empty, or a stranger finds files no Memos has.

It also runs on a server: there, set `network=dotdash_edge` and use
`--product dotdash` for the server's `cover`.

## Install

The relay goes first, dotdash relay 0.29 or later, because it creates the
network the app joins.

```sh
sudo morzer init --release oci://ghcr.io/morzecrew/dotdash-utils/memos:stable
sudo morzer --product memos secret set admin_password         # the account's password
sudo morzer --product memos apply
sudo morzer --product memos status                            # wait for healthy

sudo morzer --product dotdash-relay config set cover=http://memos:5230
```

`init` prints the release's signing key and trusts it from then on. To check
even this first release, add `--signing-key` with the release key
[this repository publishes](../reference/releases.md).

morzer undoes the last `config set` if the site cannot reach the app, so run
it only once `status` shows the app healthy. With two installations on the
machine, every morzer command names the one it means with `--product`;
`sudo morzer shell memos` opens a shell where commands mean this one.

## Parameters

| Parameter | Default | What it does |
| --- | --- | --- |
| `network` | `dotdash-relay_edge` | The site's Docker network: `dotdash-relay_edge` on a relay, `dotdash_edge` on a server. It must exist before the app is applied. |

## Updating

`/api/instance/profile` tells anyone the version, so an install left behind
becomes a rare value, and soon a vulnerable one. Each upstream release
reaches a relay in three steps: Renovate's pull request moves the pin (when
the image's tag moved, raise the app's generation in it, as its failing
check says; merge it once its checks pass), main publishes the bundle on the
dev channel, and a release tag puts it on `stable`. Then, on each machine:

```sh
sudo morzer --product memos update      # the newest stable release
```

A release that keeps Memos's image installs unattended where the machine
allows it, and `rollback` from it goes back to the release before. Memos
migrates its database forward as it starts, and an older release doesn't
promise to start on it, so a release that moves the image waits for
`morzer update`, and `rollback` from it refuses: the way back is the backup
morzer took before the update, which the refusal names (`morzer restore`).

To remove it, point the site back at its own page first, then remove the
installation. `installation list` shows its id. The data volume stays unless
you add `--purge`:

```sh
sudo morzer --product dotdash-relay config set cover=pages
sudo morzer --product memos installation remove --force --confirm <its inst_… id>
```
