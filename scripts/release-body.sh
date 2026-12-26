#!/bin/sh
# Usage: scripts/release-body.sh X.Y.Z
set -eu
cd "$(dirname "$0")/.."
version=${1:?usage: scripts/release-body.sh X.Y.Z}
scripts/check-version.sh "$version"
scripts/release-notes.sh "$version" < CHANGELOG.md
cd build
shasum -a 256 -c SHA256SUMS.txt >/dev/null
cat <<BODY

## Install

Download Wield-$version.dmg for Apple silicon or Intel (macOS 14 or later).
Open it and drag Wield to Applications.

## Verify

The app and disk image are signed by Airship Labs LLC (Team ID S83BW9J7XW)
and notarized by Apple. Save SHA256SUMS.txt beside the disk image and run:

\`\`\`sh
shasum -a 256 -c SHA256SUMS.txt
\`\`\`

SHA-256: \`$(cat SHA256SUMS.txt)\`
BODY
