# cyberchef

[CyberChef](https://github.com/gchq/CyberChef), GCHQ's "Cyber Swiss Army
Knife" for encoding, hashing, compressing and decoding data, as its project
publishes it, for a dotdash relay's or server's site. Visitors and probes that
open the domain find the app itself, ready to use with no account: a public
tool that works for anyone, unlike the login pages of the other apps here.
Teams host it for themselves so that what they paste in stays off other
people's sites.

Nothing of this repository is in it: the image is upstream's, unmodified,
pinned by tag and digest in [bundle/manifest.yaml](https://github.com/morzecrew/dotdash-utils/blob/main/cover-apps/cyberchef/bundle/manifest.yaml), with
upstream's look. Renovate proposes each new upstream release. The bundle only
joins the site's network.

Upstream's nginx serves the app's files, and everything a visitor does runs
in their browser: nothing they paste reaches the machine, and the machine
keeps nothing. There is no account, no volume and no secret.

nginx starts a worker per CPU, about 0.7 MiB each: on a test machine it used
3 MiB idle on one CPU and 13 MiB on 16, and at most 19 MiB on 16 while
serving the app and a recipe (limit 32 MiB), so the limit holds up to about
32 CPUs. It runs on amd64 and arm64. The image is 222 MB unpacked.

## What a stranger can reach

- **The app**, at `/`, titled "CyberChef", which names its version, as on
  any install. Recipes run in the visitor's browser, and a recipe in the
  address (`/#recipe=…&input=…`) runs as it opens.
- **Every file upstream ships with it**, as on any install: the standalone
  download, `CyberChef_v<version>.zip` (84 MB), and the build's
  `BundleAnalyzerReport.html`. nginx names its version in the `Server`
  header.
- **No write**: `PUT`, `POST`, `DELETE` and `PATCH` answer 404 or 405, and
  nothing on the machine changes.

## What it calls out to

Nothing. nginx serves files and asks no one, and the page loads from the
domain alone: in the smoke test, on a network with no way out, a browser
baked a recipe and asked no host but the app's. The page links to GitHub and
upstream's site; a visitor's browser goes there only if they follow a link.

## Pair it with a relay

Every relay has a site, on dotdash relay 0.29 or later (0.28 needed the
`own-site` profile): a Caddy on the Docker network `dotdash-relay_edge`,
which serves the relay's domain. cyberchef joins that network as
`cyberchef`, so the relay's `cover` parameter points at
`http://cyberchef:8080`. Caddy then passes the app every request except
subscriptions, XHTTP and your own files in `/srv/dotdash-relay`, which take
precedence over the app: keep that directory empty, or a stranger finds
files no CyberChef has.

It also runs on a server: there, set `network=dotdash_edge` and use
`--product dotdash` for the server's `cover`.

## Install

The relay goes first, dotdash relay 0.29 or later, because it creates the
network the app joins. The bundle needs morzer 0.20.0 or later, which takes a
bundle that keeps nothing to back up.

```sh
sudo morzer init --release oci://ghcr.io/morzecrew/dotdash-utils/cyberchef:stable
sudo morzer --product cyberchef apply
sudo morzer --product cyberchef status                        # wait for healthy

sudo morzer --product dotdash-relay config set cover=http://cyberchef:8080
```

`init` prints the release's signing key and trusts it from then on. To check
even this first release, add `--signing-key` with the release key
[this repository publishes](../reference/releases.md).

morzer undoes the last `config set` if the site cannot reach the app, so run
it only once `status` shows the app healthy. With two installations on the
machine, every morzer command names the one it means with `--product`;
`sudo morzer shell cyberchef` opens a shell where commands mean this one.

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
sudo morzer --product cyberchef update      # the newest stable release
sudo morzer --product cyberchef rollback    # back to the one before
```

It keeps nothing, so a rollback works too.

To remove it, point the site back at its own page first, then remove the
installation. `installation list` shows its id:

```sh
sudo morzer --product dotdash-relay config set cover=pages
sudo morzer --product cyberchef installation remove --force --confirm <its inst_… id>
```
