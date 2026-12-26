#!/bin/sh
# Usage: scripts/cut-changelog.sh <version>
# Moves the entries under "## [Unreleased]" in CHANGELOG.md to a new
# "## [<version>] - <today>" section and leaves Unreleased empty.
# Exits 1 when Unreleased has no entries.
set -eu

version=${1:?usage: scripts/cut-changelog.sh <version>}
root=$(cd "$(dirname "$0")/.." && pwd)
"${root}/scripts/check-version.sh" "$version"
plist="${root}/Resources/Info.plist"
changelog="${root}/CHANGELOG.md"

"${root}/scripts/release-notes.sh" Unreleased < "$changelog" >/dev/null

if grep -Fq "## [${version}]" "$changelog"; then
    echo "error: changelog already contains ${version}" >&2
    exit 1
fi
cut=$(mktemp "${changelog}.XXXXXX")
trap 'rm -f "$cut"' EXIT
awk -v heading="## [${version}] - $(date +%Y-%m-%d)" '
    { print }
    $0 == "## [Unreleased]" { print ""; print heading }
' "$changelog" > "$cut"
for key in CFBundleShortVersionString CFBundleVersion; do
    plutil -replace "$key" -string "$version" "$plist"
done
chmod 644 "$cut"
mv "$cut" "$changelog"
