#!/bin/sh
# Usage: scripts/bundle.sh
# Builds a release binary and assembles a signed build/Wield.app.
# Set WIELD_SIGN_IDENTITY to pick the codesigning identity.
# With no "Apple Development" identity, run scripts/dev-cert.sh once first.
# Set WIELD_ARCHS to pick the architectures, for example "arm64 x86_64" for a
# universal binary. The default is the architecture of this Mac.
# Set WIELD_VERSION and WIELD_BUILD to replace the version and build number
# from Resources/Info.plist.
# Set WIELD_TEST_HOOKS=1 to compile the test hooks in Sources/Wield/TestHooks
# and write build/verify/Wield.app instead. Never set it for a release.
# That app's executable is named WieldVerify, so "make stop" in any checkout
# leaves it running.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
out="${root}/build"
executable=Wield
bundle_id=com.airshiplabs.wield
scratch="$root/.build"
set --
if [ -n "${WIELD_PACKAGE_TEST_DIR:-}" ]; then
    # The packaging verifier must never replace a developer's signed app.
    out=$WIELD_PACKAGE_TEST_DIR
    mkdir "$out"
fi
if [ -n "${WIELD_TEST_HOOKS:-}" ]; then
    out="${root}/build/verify"
    executable=WieldVerify
    bundle_id=com.airshiplabs.wield.verify
    scratch="$root/.build/verify"
    set -- --scratch-path "${root}/.build/verify" -Xswiftc -DWIELD_TEST_HOOKS
fi
app="${out}/Wield.app"
binary="${app}/Contents/MacOS/${executable}"
dev_keychain="${HOME}/Library/Keychains/wield-dev.keychain-db"

identity=${WIELD_SIGN_IDENTITY:-}
if [ -z "$identity" ]; then
    if security find-identity -v -p codesigning | grep -q '"Apple Development'; then
        identity="Apple Development"
    elif [ -e "$dev_keychain" ]; then
        security unlock-keychain -p wield-dev "$dev_keychain"
        identity="Wield Dev"
    else
        echo "error: no stable codesigning identity found." >&2
        echo "macOS ties the Accessibility grant to the code signature." >&2
        echo "Run scripts/dev-cert.sh once to create a local certificate." >&2
        echo "Or set WIELD_SIGN_IDENTITY to an identity from:" >&2
        echo "  security find-identity -v -p codesigning" >&2
        echo "Or sign ad hoc with WIELD_SIGN_IDENTITY=- and re-grant" >&2
        echo "Accessibility after every build." >&2
        exit 1
    fi
fi

source_plist="${root}/Resources/Info.plist"
version=${WIELD_VERSION:-$(plutil -extract CFBundleShortVersionString raw "$source_plist")}
"${root}/scripts/check-version.sh" "$version"
if [ "${WIELD_BUILD:-$version}" != "$version" ] ||
   { [ -z "${WIELD_VERSION:-}" ] && [ "$(plutil -extract CFBundleVersion raw "$source_plist")" != "$version" ]; }; then
    echo "error: bundle versions must match" >&2
    exit 1
fi
case "$identity" in
    "Developer ID"*)
        if [ -n "${WIELD_SPARKLE_PUBLIC_KEY:-}${WIELD_SPARKLE_FEED_URL:-}${WIELD_TEST_HOOKS:-}" ]; then
            echo "error: release builds forbid test hooks and Sparkle overrides" >&2
            exit 1
        fi ;;
esac

archs=${WIELD_ARCHS:-$(uname -m)}
slices="${out}/slices"
plist="${app}/Contents/Info.plist"

rm -rf "$app" "$slices"
mkdir -p "${app}/Contents/MacOS" "${app}/Contents/Resources" "$slices"

if [ -n "${WIELD_SWIFT_JOBS:-}" ]; then
    set -- "$@" -j "$WIELD_SWIFT_JOBS"
fi
for arch in $archs; do
    swift build --disable-keychain --force-resolved-versions -c release --package-path "$root" --arch "$arch" "$@"
    bin_path=$(swift build --disable-keychain --force-resolved-versions -c release --package-path "$root" --arch "$arch" "$@" --show-bin-path)
    cp "${bin_path}/Wield" "${slices}/${arch}"
done

set -- "$slices"/*
if [ "$#" -eq 1 ]; then
    cp "$1" "$binary"
else
    lipo -create "$@" -output "$binary"
fi
rm -rf "$slices"
for arch in $archs; do
    lipo "$binary" -verify_arch "$arch"
done

cp "${root}/Resources/Info.plist" "$plist"
cp "${root}/Resources/AppIcon.icns" "${app}/Contents/Resources/AppIcon.icns"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier ${bundle_id}" "$plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleExecutable ${executable}" "$plist"

plutil -replace CFBundleShortVersionString -string "$version" "$plist"
plutil -replace CFBundleVersion -string "$version" "$plist"
if [ -n "${WIELD_SPARKLE_PUBLIC_KEY:-}" ]; then
    plutil -replace SUPublicEDKey -string "$WIELD_SPARKLE_PUBLIC_KEY" "$plist"
fi
if [ -n "${WIELD_SPARKLE_FEED_URL:-}" ]; then
    plutil -replace SUFeedURL -string "$WIELD_SPARKLE_FEED_URL" "$plist"
    plutil -replace WieldDevelopmentFeed -bool YES "$plist"
fi

framework="${app}/Contents/Frameworks/Sparkle.framework"
ditto "${bin_path}/Sparkle.framework" "$framework"
cp "$scratch/checkouts/Sparkle/LICENSE" "$app/Contents/Resources/Sparkle-LICENSE.txt"
for arch in $archs; do
    lipo "$framework/Sparkle" -verify_arch "$arch"
done

set -- --force --sign "$identity"
case "$identity" in
    -) ;;
    "Developer ID"*) set -- "$@" --options runtime --timestamp ;;
    *) set -- "$@" --options runtime ;;
esac
base="$framework/Versions/Current"
for helper in XPCServices/Installer.xpc XPCServices/Downloader.xpc Autoupdate Updater.app; do
    codesign "$@" "$base/$helper"
    codesign --verify --strict "$base/$helper"
done
codesign "$@" "$framework"
codesign "$@" --identifier "$bundle_id" --entitlements "${root}/Resources/Wield.entitlements" "$app"
codesign --verify --deep --strict "$app"
echo "$app"
