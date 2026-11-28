# Releases

Every bundle is `ghcr.io/morzecrew/dotdash-utils/<bundle>`: `:stable` and
`:X.Y.Z` are releases, signed with the release key, all from one tag and one
[changelog](changelog.md); `:main` follows `main`, signed with the dev key.
`morzer init` trusts the key a release ships; `--signing-key <key>` checks even
the first release against one of these minisign public keys:

| Key | Public key |
| --- | --- |
| release | `KEY_RELEASE` |
| dev | `KEY_DEV` |

These docs are versioned with the releases: the version menu shows each
released minor, and `dev` follows `main`.
