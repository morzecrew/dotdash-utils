# Spec 0003 — Unattended updates for stateful cover apps

- **Status:** ✅ Complete. P1 (the generation, migrate hooks and CI check for the four apps) shipped 2026-12-14 in #58; unreleased.
- **Scope:** Lets a release of uptime-kuma, gotify, memos or beszel install
  without an operator when it keeps the app's image, and keeps a release that
  moves the image waiting for one. Each of the four declares a data
  generation through morzer's `database_schema_produces` and
  `database_schema_max`, with `rollback_safe: true`; a migrate hook reports
  the generation so morzer records it; a pull-request check fails an image
  move that does not raise it; `upgrade_from` floors guard the move from
  releases that declare none. Touches the four bundles' `manifest.yaml` and
  `hooks/migrate`, `.github/workflows/pr.yml` and a new
  `.github/generation.sh`, the four apps' smokes and cover docs. Contract
  change: the four bundles' `compatibility` and `operations` blocks. Not in
  scope: the other cover apps and utilities, morzer itself, and the dotdash
  manager's "unattended" label (§8).
- **Related:** [uptime-kuma manifest](../../../cover-apps/uptime-kuma/bundle/manifest.yaml),
  [beszel's migrate hook](../../../cover-apps/beszel/bundle/hooks/migrate),
  [pr.yml](../../../.github/workflows/pr.yml),
  [renovate.json](../../../renovate.json), morzer's
  `domain.AssessUnattended` and `domain.AssessRollback`
  (`internal/domain/version.go`) and its manifest reference
  ("`database_schema_produces` is what opts a release into unattended
  updates").

---

## 1. Summary

Each stateful cover app carries a number, its data generation, that goes up
by one exactly when its pinned image moves to a new tag. A release declares
it as the schema its migrations leave and the newest it can read, and
declares `rollback_safe: true`. morzer's unattended gate then lets a release
through when its generation is no higher than the installed release's, and
holds it for an operator when it is higher, which happens only when the
image moved. A migrate hook reports the generation so `morzer rollback` and
a failed update refuse to put an older image on data a newer one migrated.

## 2. Motivation

- uptime-kuma, gotify, memos and beszel declare `rollback_safe: false` in
  every release since 0.1.0 (memos since its first, 0.6.0), because each
  migrates its database forward as it starts and an older image does not
  promise to start on a newer one's data.
- morzer installs a release unattended only past its gate, and the gate
  refuses any release whose `rollback_safe` is false. A release the dotdash
  manager publishes to a machine goes through the same gate there. So every
  release of these four waits for someone to run `morzer update` on each
  machine.
- Most of those releases change nothing in the app. uptime-kuma's image has
  been `2.5.13-slim-rootless` since 0.1.2, gotify's `3.2.0` since 0.4.1,
  beszel's `0.21.2` since 0.1.0; 0.4.0 to 0.6.0 changed nothing under
  `cover-apps/uptime-kuma`.

## 3. Current state

**The four bundles.** `compatibility` holds `min_manager_version: "0.16.0"`
and `rollback_safe: false`; uptime-kuma, gotify and memos add
`database: none` and have no `operations.migrate`; beszel has no
`database: none` and a `migrate` hook (`hooks/migrate`, 30 s) that only
checks its `password_env` secret. Each has one image, `images.app`, pinned
`repo:tag@sha256:…`. Renovate moves these pins in one grouped pull request a
week (`groupName: "bundle images"`), digest-only rebuilds included; a person
merges it once the smoke passes. Every bundle in the repository is released
under one version from one tag.

**Image history** (`images.app` per release tag):

| App | Image tag | Releases |
| --- | --- | --- |
| uptime-kuma | `2.5.12-slim-rootless` | 0.1.0–0.1.1 |
| uptime-kuma | `2.5.13-slim-rootless` | 0.1.2–0.6.0 |
| gotify | `3.1.1` | 0.1.0–0.4.0 |
| gotify | `3.2.0` | 0.4.1–0.6.0 |
| beszel | `0.21.2` | 0.1.0–0.6.0 |
| memos | `26.11.3` | 0.6.0 |

**morzer** (read at v0.26.0; the gate and rollback code is the same at
0.16.0, the bundles' `min_manager_version`):

- *Manifest validation.* `compatibility.database` is `none` or absent.
  Beside `none`, any non-zero `database_schema_min`, `_max` or `_produces`,
  and any `operations.migrate` step, is refused. Absent `database` with the
  schema fields and no migrate step is accepted. Only `backup.data: none`
  zeroes the three fields, and these apps do not declare it.
- *The unattended gate* (`AssessUnattended`, for a channel's release and for
  a release the manager names under `sync.allow_release=gated`). Beyond a
  pinned signing key and the pre-update backup not being skipped: a target
  that declares neither `database: none` nor `database_schema_produces > 0`
  is refused; otherwise it runs `AssessRollback(target, installed,
  target.produces)`, which refuses when the target's `rollback_safe` is false
  and when `target.produces > installed.max`, the second only when both are
  above 0. An installed release that declares no `database_schema_max` is
  never compared: the schema half passes. `CheckUpgrade` runs beside it and
  refuses an installed version outside the target's `upgrade_from`.
- *The recorded schema.* An update or apply records, as the release's
  `schema_at_install`, the `schema_version` a migrate hook writes on fd 3
  (for a `runtime-service` step that reports nothing, the declared
  `database_schema_produces`). With no migrate step nothing is recorded (0).
  `morzer status --json` shows it as `current_release.schema_at_install`.
- *`morzer rollback`* (to the previous release, or `--to` any release still
  in the machine's store, three by default) runs `AssessRollback(leaving,
  returning_to, recorded)`: refused when the release left declares
  `rollback_safe: false`, or when the recorded schema is above the returned-to
  release's max (both above 0). `--force` does not bypass it; the refusal
  names the newest backup for `morzer restore`.
- *A failed update* brings the previous release's containers back on the
  same data, unless its migrate step passed the point of no return: the same
  assessment, on the reported or declared schema against the previous
  release's max. With no migrate step it always brings them back, so today a
  failed update of uptime-kuma, gotify or memos can start the older image
  on data the newer one migrated, whatever `rollback_safe` says.
- *An update* (`CheckUpgrade`) refuses a target whose max is below the
  recorded schema.

**The dotdash manager** reads a release alone: unattended is
`rollback_safe` and (`database: none`, `backup.data: none` or a
`database_schema_produces` above 0). It does not compare against what a
machine runs.

## 4. Goals / Non-goals

**Goals**

- A release that keeps an app's image installs unattended wherever the
  machine allows unattended updates.
- A release that moves the image never does, however many releases an
  update skips.
- `morzer rollback` and a failed update never start an older image on data a
  newer one migrated; the way back across a move is the pre-update backup.

**Non-goals**

- Proving which upstream releases migrate: every tag move counts (row 4).
- The other cover apps: vaultwarden already installs unattended
  (`database: none`, `rollback_safe: true`, an older Vaultwarden shown to
  start on a newer one's data); the rest keep no data.

## 5. Design

### 5.1 The data generation

Each of the four declares one integer N, starting at 1:

```yaml
compatibility:
  min_manager_version: "0.16.0"
  rollback_safe: true
  # The data generation: one more each time the image's tag moves (spec 0003).
  database_schema_produces: 1
  database_schema_max: 1
```

`database: none` goes (morzer refuses the fields beside it).
`database_schema_min` is left out: the gate does not read it, and
`CheckUpgrade` only warns below it. `produces` and `max` are always equal:
an image starts on its own generation and migrates older ones, and does not
promise to start on a newer one.

Over an installed release at generation M, the gate compares N with M: N ≤
M installs unattended, N > M waits for `morzer update`. Because N rises
with every image move and never falls, any release past a move, including
a later one that keeps the moved image, is above every release before the
move. A machine that skips releases is compared on the generations alone.

### 5.2 The migrate hook

morzer learns the generation the data is at only from a migrate step, so
each app gets one: a new `hooks/migrate` for uptime-kuma, gotify and memos,
and beszel's existing hook keeps its password check and adds the report.

```yaml
operations:
  migrate:
    kind: hook
    command: ["hooks/migrate"]
    timeout: 30s
```

```sh
n=$(sed -n 's/^  database_schema_produces: *//p' manifest.yaml)
[ -n "${n}" ] || { echo "manifest.yaml declares no database_schema_produces" >&2; exit 1; }
printf '{"schema_version":%s}' "${n}" >&3
```

The hook runs in the release's root, before the services start, on every
apply, update and restore; morzer's result descriptor is always fd 3. It
migrates nothing: the app does that as it starts. Recording N before the
start is what makes a failed update that raised N stop for an operator
instead of bringing back the older image (§5.5).

### 5.3 Who raises it

Renovate moves images and cannot raise a number (hosted Renovate runs no
post-upgrade commands). A pull-request job, `.github/generation.sh` run from
`pr.yml`, compares every bundle manifest that declares
`database_schema_produces` at the pull request's base and head, and fails
when:

1. an image's `repo:tag` moved (digest ignored) and the generation is not
   one more than the base's:
   `<bundle>: its image moved from <old> to <new>, so its generation (database_schema_produces and database_schema_max) goes from <n> to <n+1>`;
2. the generation went down, or was removed;
3. `produces` and `max` differ;
4. the base declared no generation and an image moved: the release that
   first declares one keeps its images;
5. under row 10's floors, the generation is above 1 and the manifest
   declares no `upgrade_from`.

A person raises the number with a commit on Renovate's branch. A bundle
change that leaves data the previous release cannot read (a setup script,
a config the app migrates) raises it too, by hand: the check sees images
only.

### 5.4 The first release that declares it

Call it K (0.7.0 if P1 ships in the release after 0.6.0). It keeps every
image of 0.6.0 and declares generation 1. Every installed release declares
no max, so the gate does not compare and K installs unattended over all of
them: right where the installed image is K's, wrong for gotify before 0.4.1
and uptime-kuma before 0.1.2. And a machine that has not run K would take
any later release past an image move unattended too, its undeclared
release again uncompared, breaking §4's second goal.

The lean (row 10) closes both with `upgrade_from`, which morzer checks for
unattended and attended updates alike and `--force` does not bypass:

- At generation 1: gotify `">=0.4.1"`, uptime-kuma `">=0.1.2"` (the first
  releases with K's images); none for beszel and memos, whose image never
  moved.
- From generation 2: `">=K"`, set by the pull request that raises the
  app's generation to 2 (check 5 fails it otherwise).

A machine below a floor is told the release accepts upgrades from the
floor, and an operator runs `morzer update --to` the floor's release first.
morzer could make the floors unneeded (§8).

No image move may merge between P1 and K's tag: K would then declare
generation 2 with a `">=K"` floor that refuses every machine.

### 5.5 Rollback

- From a release that kept the generation, `morzer rollback` returns to the
  previous release's containers on the same data, as vaultwarden's does
  today.
- From one that raised it, morzer refuses: the recorded generation is above
  the previous release's max. The refusal names the newest backup, the one
  taken before the update, and `morzer restore` puts it back.
- A failed update that raised it stops at `requires-manual-intervention`
  with the restore named, instead of starting the previous containers.
- `rollback_safe: true` alone would allow all three; the recorded
  generation (§5.2) is what refuses them.

### 5.6 Alternatives considered

- **Keep `rollback_safe: false`.** Every release needs an operator on every
  machine, the problem this spec exists for.
- **`rollback_safe` per release, true when the image stayed.** The gate
  reads only the target's flag. A machine on release A, with B moving the
  image (false) and C keeping B's image (true), updates from A to C
  unattended across the move.
- **Per-app release tags,** so an unchanged app gets no release. An image
  move still needs `rollback_safe: false`, and so does any bundle change,
  while the release workflows, the changelog and the dotdash manager (which
  takes one version for all cover apps) all change.
- **`database: none` with `rollback_safe: true`, as vaultwarden.** True only
  where an older image is shown to start on a newer one's data; not
  promised by these four, and morzer's reference warns that an app which
  migrates at start must not pass the gate by declaring no migrate step.
- **A `runtime-service` migrate step, so morzer records `produces` itself.**
  It needs a service and an image to run; the hook is three lines.

## 6. Tests

- `generation.sh` runs on every pull request that touches a bundle; the
  phase runs it against two local commits, an image moved without the bump
  (fails with the message above) and with it (passes), and logs both.
- Each of the four smokes, after install, reads `morzer status --json` and
  expects `current_release.schema_at_install` to equal the manifest's
  `database_schema_produces`.
- Not tested in CI: the gate across two published releases. It is morzer's
  logic, tested there; §3 states the behaviour this spec relies on.

## 7. Docs

The "Updating" section of the uptime-kuma, gotify, memos and beszel pages:
a release that keeps the app's image installs unattended where the machine
allows it; one that moves the image waits for `morzer update`, and
`rollback` from it refuses and names the backup for `morzer restore`. The
changelog says the four now update unattended when their image stays, and
names the floors.

## 8. Out of scope

- **morzer.** It counts an undeclared max on the release returned to as
  compatible. A morzer change to count it as unable to read a known schema
  would make K need an operator once everywhere, refuse `rollback --to` a
  release from before the generations, and retire the floors; the bundles
  would raise `min_manager_version` to the morzer that has it.
- **The dotdash manager's label.** It judges a release alone (§3), so after
  P1 it calls every release of the four unattended, image move or not, and
  with auto-apply names it at the apps' hour. morzer's gate on each machine
  still holds an image move, so nothing unsafe installs, but the manager
  says "sent" where it means "needs you". Comparing against the machine's
  running release is a dotdash change.
- **vaultwarden and the stateless apps:** unchanged (§4).

## 9. Risks

- **A generation raised by more than one, or by hand without a move.**
  Harmless: only the order matters, and a needless raise costs one attended
  update.
- **Upstream retags a version over different code.** Under row 4's lean a
  digest-only change keeps the generation; the pins are full version tags,
  and a retag that migrates would install unattended.
- **`morzer rollback --to` a release from before the generations**, while
  it stays in the machine's store (three releases), is allowed after an
  image move: that release declares no max. It is an operator naming an old
  release by hand; the morzer change in §8 closes it.
- **A wrong floor value** lets a machine on an old release jump a move
  unattended; check 5 catches a missing floor, not a wrong one.

## 10. Decisions

The decision rows are in [decisions.yaml](decisions.yaml).

## 11. Phasing

- **P1 — Generations for the four apps.** The `compatibility` blocks at
  generation 1 with `rollback_safe: true`, the migrate hooks, the
  generation-1 floors, `generation.sh` in `pr.yml`, the smoke assertions,
  docs and changelog. Settles every row, row 4 and row 10 by their choice.
  Released as K with no image move merged since 0.6.0. The `">=K"` floors
  come later, each with the pull request that raises an app to generation 2.
