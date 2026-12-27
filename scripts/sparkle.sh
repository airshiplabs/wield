#!/bin/sh
# Fetch only Sparkle's release tools. SwiftPM supplies the app framework.
set -eu
version=2.11.0
sha=34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e
root=$(cd "$(dirname "$0")/.." && pwd)
dest="$root/.build/sparkle"
mkdir -p "$dest"
if [ "$#" -eq 0 ] && [ -f "$dest/sparkle-bin/.sha256" ] && [ "$(cat "$dest/sparkle-bin/.sha256")" = "$sha" ] &&
   [ -x "$dest/sparkle-bin/sign_update" ] && [ -x "$dest/sparkle-bin/generate_keys" ] && [ -x "$dest/sparkle-bin/generate_appcast" ]; then
    exit 0
fi
tmp=$(mktemp -d "$dest/install.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
if [ "$#" -eq 1 ]; then
    cp "$1" "$tmp/archive"
else
    curl -fsSL --proto '=https' --proto-redir '=https' --retry 2 -o "$tmp/archive" \
        "https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-$version.tar.xz"
fi
if ! printf '%s  %s\n' "$sha" "$tmp/archive" | shasum -a 256 -c -; then
    echo 'Sparkle SHA-256 mismatch' >&2
    exit 1
fi
tar -xJf "$tmp/archive" -C "$tmp" bin
for tool in sign_update generate_keys generate_appcast; do
    test -x "$tmp/bin/$tool"
done
echo "$sha" > "$tmp/bin/.sha256"
rm -rf "$dest/sparkle-bin"
mv "$tmp/bin" "$dest/sparkle-bin"
