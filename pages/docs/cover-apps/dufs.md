# dufs

[Dufs](https://github.com/sigoden/dufs), a small file server with a web page
and WebDAV, as its project publishes it, for a dotdash relay's or server's
site. Visitors and probes that open the domain meet its password prompt, as
on any install that keeps its files to its own people.

Nothing of this repository is in it: the image is upstream's, unmodified,
pinned by tag and digest in [bundle/manifest.yaml](https://github.com/morzecrew/dotdash-utils/blob/main/cover-apps/dufs/bundle/manifest.yaml).
Renovate proposes each new upstream release. The bundle sets only its logins,
from a secret, serves its own volume read-only, and joins the site's network.

It used 3 MiB of memory idle and at most 9 MiB on a test machine while
serving a file and its page (limit 32 MiB), and runs on amd64 and arm64. The
image is 4 MB unpacked: dufs alone, with no shell.

## The logins

Upstream's default is no password at all. Here dufs reads its configuration
file from the `config` secret, and that file holds its logins: a line
`auth:`, then one line per account, read-only on every path.

```yaml
auth:
  - "alice:$6$…@/:ro"
```

The password may be plain or a SHA-512 crypt hash (`$6$…`), as
`openssl passwd -6` makes it; it must not hold `@/`, and the name no `:`.
dufs reads the file as it starts, so a new `config` takes effect at the next
`apply`. Keep the file to its logins: an `allow-…` line there turns on what
the bundle keeps off.

## What it serves

Its volume, `dufs_files`, mounted read-only, starts empty: put in it what
you want your people to find, or leave it empty, as a stranger never sees
past the prompt.

```sh
sudo cp -r ./files/. "$(sudo docker volume inspect -f '{{.Mountpoint}}' dufs_files)/"
```

## What a stranger can reach

- **The password prompt**, at every path: `401`, `Basic realm="DUFS"`, with
  no page, as on any install with logins.
- What every install answers anyone: `/__dufs__/health`, and its page's
  files under `/__dufs_v<version>__/`, which confirm a version only to whoever
  guesses it. `OPTIONS` lists the WebDAV methods.
- **No write**: `PUT`, `POST`, `DELETE`, `PATCH` and every WebDAV write
  answer 401, and with a password 403. Upload, delete, archive, search and
  links out of the volume stay off, as upstream ships them.
- **A share link, if you make one**: signed in, `?tokengen` on a path gives
  a token, and `?token=…` opens that path without a password for three
  days, as on any install; dufs has no switch for it. Changing the password
  ends every token.
- **No limit on sign-in tries**, as upstream has none: the password's length
  is what holds. Make it long and random.

## What it calls out to

Nothing. dufs serves files and asks no one, and its page loads from the
domain alone: in the smoke test, on a network with no way out, a browser
signed in, listed the volume and asked no host but the app's.

## Pair it with a relay

Every relay has a site, on dotdash relay 0.29 or later (0.28 needed the
`own-site` profile): a Caddy on the Docker network `dotdash-relay_edge`,
which serves the relay's domain. dufs joins that network as `dufs`, so the
relay's `cover` parameter points at `http://dufs:5000`. Caddy then passes
the app every request except subscriptions, XHTTP and your own files in
`/srv/dotdash-relay`, which take precedence over the app: keep that
directory empty, or a stranger finds files past a prompt that should guard
them all.

It also runs on a server: there, set `network=dotdash_edge` and use
`--product dotdash` for the server's `cover`.

## Install

The relay goes first, dotdash relay 0.29 or later, because it creates the
network the app joins.

```sh
sudo morzer init --release oci://ghcr.io/morzecrew/dotdash-utils/dufs:stable
printf 'auth:\n  - "alice:%s@/:ro"\n' "$(openssl passwd -6)" \
  | sudo morzer --product dufs secret set config                # asks for alice's password
sudo morzer --product dufs apply
sudo morzer --product dufs status                             # wait for healthy

sudo morzer --product dotdash-relay config set cover=http://dufs:5000
```

`init` prints the release's signing key and trusts it from then on. To check
even this first release, add `--signing-key` with the release key
[this repository publishes](../reference/releases.md).

The health check asks dufs from the machine, as its image holds no client:
healthy once it answers and asks for a password at `/`. morzer undoes the
last `config set` if the site cannot reach the app, so run it only once
`status` shows the app healthy. With two installations on the machine, every
morzer command names the one it means with `--product`;
`sudo morzer shell dufs` opens a shell where commands mean this one.

## Parameters

| Parameter | Default | What it does |
| --- | --- | --- |
| `network` | `dotdash-relay_edge` | The site's Docker network: `dotdash-relay_edge` on a relay, `dotdash_edge` on a server. It must exist before the app is applied. |

## Updating

Each upstream release reaches a relay in three steps: Renovate's pull
request moves the pin (merge it once its smoke install passes), main
publishes the bundle on the dev channel, and a release tag puts it on
`stable`. Then, on each machine:

```sh
sudo morzer --product dufs update      # the newest stable release
sudo morzer --product dufs rollback    # back to the one before
```

It keeps nothing of its own, and only reads its files, so a rollback works
too.

To remove it, point the site back at its own page first, then remove the
installation. `installation list` shows its id. The `dufs_files` volume, with
the files you put in it, stays unless you add `--purge`:

```sh
sudo morzer --product dotdash-relay config set cover=pages
sudo morzer --product dufs installation remove --force --confirm <its inst_… id>
```
