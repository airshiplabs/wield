---
name: releasing
description: Releases Wield. Picks the next version from the commits since the last tag, cuts the changelog entry in a pull request, signs and pushes the tag with scripts/release.sh, and checks the draft GitHub release. Use when the user says "release Wield", or explicitly asks to cut, tag, or publish a release. Never infer from merged work or passing checks.
---

# Releasing

`scripts/release.sh` signs and pushes the tag. `.github/workflows/release.yml`
builds, signs and notarizes the universal app and disk image on GitHub.
The workflow creates a draft. Publishing is a separate owner decision.

## Before the first release

Wield’s public key is committed as `SUPublicEDKey` in `Resources/Info.plist`.
Use the matching private key in the owner’s login Keychain under the Sparkle
account `com.airshiplabs.wield`. Back it up in a password manager. Keep the
same key across releases so installed copies can verify the next update.
An empty key disables the updater and blocks release.
Sparkle 2.11.0 is pinned for Wield only. WieldCore has no dependencies.

In GitHub's `release` environment, restrict deployments to protected `v*`
tags. Configure the six secrets below. Use the exported base64 key as-is
for Sparkle. Never paste private values into issues, commands or logs.

- `DEVELOPER_ID_P12_BASE64` and `DEVELOPER_ID_P12_PASSWORD`
- `NOTARY_KEY_P8_BASE64`, `NOTARY_KEY_ID` and `NOTARY_ISSUER_ID`
- `SPARKLE_EDDSA_PRIVATE_KEY`

Run `scripts/sparkle.sh` to install the pinned tools. The owner can then
transfer the matching private key from Keychain directly:

```sh
(
  set -eu
  umask 077
  directory=$(mktemp -d)
  trap 'rm -f "$directory/key" && rmdir "$directory"' EXIT
  .build/sparkle/sparkle-bin/generate_keys --account com.airshiplabs.wield -x "$directory/key"
  gh secret set SPARKLE_EDDSA_PRIVATE_KEY --env release < "$directory/key"
)
```

## Prepare a release

The first release uses `minor` to produce `v0.1.0`.

1. Run `scripts/release.sh -n patch`. Line one is a tag; the rest are the
   commits on `origin/main` since the last tag. If it stops with "no commits",
   say so and stop.
2. Pick the bump from the commit subjects, unless the user named one:
   - `!` after the type, or `BREAKING CHANGE` in a body: `major`. While the
     last version is 0.x, use `minor`.
   - Any `feat`: `minor`.
   - Otherwise: `patch`.
3. Run `scripts/release.sh -n <bump>` to get the tag. The version is the tag
   without its `v`.
4. On a new branch from `origin/main`, compare `## [Unreleased]` in
   `CHANGELOG.md` with the commit list. Add a bullet for each change a user
   of the app would notice that has none. Leave out docs, site, CI, and
   refactors.
5. Run `scripts/cut-changelog.sh <version>`. Show the user
   `scripts/release-notes.sh <version> < CHANGELOG.md`: these are the release
   notes.
6. Run `scripts/generate-appcast.py <version> --check-config`. Commit
   `CHANGELOG.md` and `Resources/Info.plist` together and open a pull request titled
   `docs: add the changelog entry for <version>`. Merging it is the user's
   approval to release. Never merge it yourself.
7. When the user says it merged, run `scripts/release.sh <bump>`. A pushed
   tag is public and is never moved.
   - If it stops because `origin/main` has commits after the changelog entry,
     go back to step 4 for those commits and edit the cut section in a new
     pull request.
   - If it stops on the signature, report the error and stop. Never push an
     unsigned tag.
8. Find the run: `gh run list --workflow release.yml --branch <tag> --limit 1
   --json databaseId,status,url`. Watch it in the background with
   `gh run watch <id> --exit-status`. Notarization takes most of the time.
9. On success, run `gh release view <tag> --json url,isDraft,assets`. Confirm
   the draft contains `Wield-<version>.dmg`, `SHA256SUMS.txt` and `appcast.xml`.
   Download all three with `gh release download <tag> -D <empty-directory>`.
   Verify with `shasum -a 256 -c SHA256SUMS.txt` inside that directory and
   `scripts/generate-appcast.py <version> --verify --directory <directory>`
   from the tagged checkout with OpenSSL 3 or later. Compare the notes with
   the changelog and confirm this version supersedes Latest. Report the
   draft URL and stop for explicit publication approval. Only then run
   `gh release edit <tag> --draft=false --latest`. Verify that
   `https://github.com/airshiplabs/wield/releases/latest/download/appcast.xml`
   matches the verified feed. Check for Updates from the previous release
   when one exists.
10. On failure, run `gh run view <id> --log-failed` and report the step, the
    cause, and the fix.
    - A failure outside the code, such as a notarization timeout: run
      `gh run rerun <id> --failed` and watch again.
    - A failure in the code: land the fix through a pull request, then
      release the next `patch`. Leave the failed tag where it is.
