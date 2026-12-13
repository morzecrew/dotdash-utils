# Spec 0002 — Five more cover apps

- **Status:** 🚧 In progress. P1 (CyberChef) and P5 (Dufs) shipped 2026-12-13 in #47 and #51 with dotdash #637; P3 (Excalidraw) and P4 (OmniTools) failed admission, their pages fetching from other hosts; P2 (Memos) remains, cleared by the owner to run as user 10001.
- **Scope:** Five new cover-app bundles: CyberChef, Memos, Excalidraw,
  OmniTools and Dufs, each upstream's image as published, under the rules
  the five existing apps keep, admitted by checks added to each bundle's
  smoke. Touches `cover-apps/<name>/`, `.github/smoke.d/`, the README and
  cover docs, Renovate, and per app the dotdash manager's cover catalog (a
  dotdash PR each). Contract changes: five new bundles and five new manager
  catalog entries. Not in scope: other apps, changes to the five existing
  bundles, a benchmark harness, and anything in dotdash's transport.
- **Related:** [README](../../../README.md) ("Every app keeps these rules"),
  [registry bundle](../../../cover-apps/registry/bundle/compose/compose.yaml),
  [smoke.d](../../../.github/smoke.d/), dotdash
  `images/manager/src/dotdash_manager/core/roster.py` and `core/cover.py`,
  dotdash-utils#8 (MPTCP)

---

## 1. Summary

Five more apps a server's or relay's site can pass visitors to: three that
run in the visitor's browser with no account (CyberChef, Excalidraw,
OmniTools) and two behind a login (Memos, Dufs). Each ships as its own
bundle, admitted when its smoke proves it stays within its memory cap,
offers a stranger no first-run page or write, and works with no outbound
network.

## 2. Motivation

- Five apps are few: a group that spreads apps across its machines, as the
  README advises, runs out of faces.
- The existing five are all logins or status pages. A public tool that works
  for anyone who opens it is a different kind of live site.
- All five candidates are maintained, popular, single-container and small:
  CyberChef 36.7k stars (Apache-2.0), Memos 65.1k (MIT), Excalidraw 137k
  (MIT), OmniTools 10.9k (MIT), Dufs 11.3k (Apache-2.0).

## 3. Current state

- **Bundles.** `cover-apps/<name>/bundle/` with a morzer manifest, compose,
  hooks and docs; images pinned by tag and digest and moved by Renovate.
  Compose keeps one container on the site's external network
  (`dotdash-relay_edge` by default) with an alias, no published port,
  `read_only`, `cap_drop: [ALL]`, `no-new-privileges`, `mem_limit`,
  `pids_limit` and tmpfs for scratch; Go apps set
  `GODEBUG: multipathtcp=0` (registry compose).
- **Rules.** README: upstream's image as published and its defaults except
  what closes a first-run page, signups, update checks and outbound calls;
  no public first-run page; data on a volume; the site's network alone.
- **Smoke.** `.github/smoke.d/<nn>-<app>.sh` per app, each checking the
  stranger's view from outside the container (`60-registry.sh`), plus
  `90-mptcp.sh`.
- **Manager.** The cover catalog is closed: `COVER_APPS` in
  `core/roster.py` and `URLS` and `DOMAIN` in `core/cover.py` name the five
  apps; the manager installs, swaps and removes only those.
- **Images, checked 2026-12-13.** Every candidate's image index carries
  linux/amd64 and linux/arm64. Release tags: `ghcr.io/gchq/cyberchef`
  11.7.0, `neosmemo/memos` 26.11.3, `iib0011/omni-tools` 0.7.0,
  `sigoden/dufs` v0.47.0. `excalidraw/excalidraw` has only `latest` and
  `sha-<commit>`, built from master.

## 4. Goals / Non-goals

**Goals**

- Five bundles a manager can install, swap and remove like the existing
  five.
- Each admitted by measurable checks in its own smoke.

**Non-goals**

- A separate benchmark harness (30-minute idle runs, multi-client load,
  paired dotdash throughput): the owner chose checks in the smoke.
- Collaboration, sharing or sync in any app.
- Substituting another app for one that fails admission.

## 5. Design

### 5.1 Admission, in each app's smoke

Every new bundle's smoke runs its app's ordinary workflow, then checks:

1. **Memory.** The container's cgroup `memory.peak` stays under its
   `mem_limit`, and `memory.events` shows no `oom_kill`.
2. **A stranger's view.** From the rig, at the container's address: the
   page an anonymous visitor gets, no first-run page, and every write a
   stranger could try refused.
3. **No outbound network.** The app does its workflow on a site network
   created `internal: true`, so it needs nothing from the internet.
4. **Hardening.** No published port, read-only root, no capabilities,
   `no-new-privileges`, one network.

### 5.2 The browser apps: CyberChef, Excalidraw, OmniTools

Upstream's nginx image serving the app's static files; no account, no
volume, no secret: nothing on the server changes when a visitor uses it,
and what a visitor makes stays in their browser. `mem_limit: 32m`, raised
to 64m only if the smoke's peak needs it. A writable tmpfs for nginx's
runtime paths where the image needs one. The smoke checks a transform or a
drawing's export works in a headless browser, and the browser asks no host
but the site's.

### 5.3 Memos

`neosmemo/memos` at a release tag, SQLite on a volume at
`/var/opt/memos`, `GODEBUG: multipathtcp=0`. Its first user becomes the
admin, so the bundle creates that account before the site can reach it
(row 7), registration off, no public memos, no webhooks or remote storage.
`mem_limit: 64m`, raised to 128m only if the smoke's peak needs it.

### 5.4 Dufs

`sigoden/dufs` at a release tag serving a dedicated volume, read-only, every
path behind a login, from a config file the secrets render (never a
password on the command line). No upload, delete, archive, search or
symlink following. `mem_limit: 32m`.

### 5.5 The manager

Per app, a dotdash PR adds it to `COVER_APPS`, `URLS` and, if it answers on
the site's own domain, `DOMAIN`, with the manager's install, swap and
remove tests.

## 6. Tests

Each app's smoke (5.1) in bundle-ci on amd64 and arm64; the manager's
tests per catalog entry. Not tested: load beyond one visitor, long idle
runs, and dotdash throughput beside the app; an app whose smoke peak sits
near its cap is raised a tier instead.

## 7. Out of scope

- A benchmark harness: a later spec if smoke peaks prove misleading.
- Excalidraw's collaboration server, Memos' sharing, Dufs' uploads.
- Changes to the five existing bundles.

## 8. Risks

- **Excalidraw tracks master.** Pinned by digest; each Renovate update is
  whatever master was, tested by the same smoke before it merges.
- **A static app's page calls out** (fonts, libraries, analytics). The
  smoke's browser check fails the app; it is rejected rather than patched.
- **Memos' bootstrap** depends on what the pinned release supports; the
  phase settles row 7 against that release.

## 9. Decisions

The decision rows are in [decisions.yaml](decisions.yaml).

## 10. Phasing

- **P1 — CyberChef**, with the shared admission checks (5.1) the later
  phases reuse.
- **P2 — Memos.**
- **P3 — Excalidraw.**
- **P4 — OmniTools.**
- **P5 — Dufs.**

Each phase is the bundle, its smoke, docs, Renovate and its dotdash
manager PR. An app that fails admission ends its phase with the reason
logged, and the next starts.
