#!/bin/sh
# Usage: scripts/make-dmg.sh X.Y.Z
set -eu
cd "$(dirname "$0")/.."
version=${1:?usage: scripts/make-dmg.sh X.Y.Z}
scripts/check-version.sh "$version"
cd build
dmg="Wield-$version.dmg"
for key in CFBundleShortVersionString CFBundleVersion; do
    test "$(plutil -extract "$key" raw Wield.app/Contents/Info.plist)" = "$version"
done
codesign --verify --deep --strict Wield.app
stage=$(mktemp -d "$PWD/disk.XXXXXX")
trap 'rm -rf "$stage"' EXIT
ditto Wield.app "$stage/Wield.app"
ln -s /Applications "$stage/Applications"
hdiutil create -volname Wield -fs HFS+ -format UDZO -ov -srcfolder "$stage" "$dmg"
case "${WIELD_SIGN_IDENTITY:-}" in
    ""|-) ;;
    *) codesign --sign "$WIELD_SIGN_IDENTITY" --timestamp --identifier com.airshiplabs.wield.dmg "$dmg"
       codesign --verify --strict "$dmg" ;;
esac
hdiutil verify "$dmg"
shasum -a 256 "$dmg" > SHA256SUMS.txt
