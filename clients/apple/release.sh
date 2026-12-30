#!/usr/bin/env bash
# Builds a FluxArc release into release/: FluxArc.zip and appcast.xml, ready for a GitHub release.
# Needs Xcode, Rust, TailscaleCore.xcframework (tailscale/build.sh), MoonlightCore.xcframework
# (scripts/build-moonlight.sh) and the Sparkle key in the
# Keychain (account "fluxarc"). SIGN_ID names a codesign identity; "-" signs ad hoc.
set -euo pipefail
cd "$(dirname "$0")"
repo=suservu123/FluxArc
public_key=uPuLwtKlsgkwHoZCaDv+1qLZ0rxf+XlBAWBZ/4Wps3w=
sign_id="${SIGN_ID:--}"
build="$(date +%Y%m%d%H%M)"
tag="fluxarc-$build"
out="$PWD/release"
cache="${RELEASE_CACHE:-$PWD/.release-cache}"

# Keep the builder's home folder out of the shipped binary.
# C and C++ dependencies write __FILE__, which rustc's remap does not reach.
export CFLAGS="-ffile-prefix-map=$HOME=~" CXXFLAGS="-ffile-prefix-map=$HOME=~"
(cd ../.. && RUSTFLAGS="--remap-path-prefix=$HOME=~" CARGO_TARGET_DIR="$cache/rust" \
    MAC_TARGETS=aarch64-apple-darwin bash scripts/build-xcframework.sh)
xcodebuild -project Punktfunk.xcodeproj -scheme Punktfunk -configuration Release \
    -destination platform=macOS,arch=arm64 ARCHS=arm64 ONLY_ACTIVE_ARCH=YES \
    -derivedDataPath "$cache/xcode" CODE_SIGNING_ALLOWED=NO \
    OTHER_SWIFT_FLAGS="\$(inherited) -file-prefix-map $HOME=~" \
    ASSETCATALOG_COMPILER_APPICON_NAME=FluxArc INFOPLIST_KEY_CFBundleDisplayName=FluxArc \
    INFOPLIST_KEY_CFBundleName=FluxArc PRODUCT_BUNDLE_IDENTIFIER=io.unom.punktfunk.clone build

rm -rf "$out" && mkdir -p "$out"
app="$out/FluxArc.app"
ditto "$cache/xcode/Build/Products/Release/Punktfunk.app" "$app"
strip -S "$app/Contents/MacOS/Punktfunk"
set_key() { plutil -replace "$1" "$2" "$3" "$app/Contents/Info.plist"; }
set_key CFBundleName -string FluxArc
set_key CFBundleDisplayName -string FluxArc
set_key CFBundleVersion -string "$build"
set_key SUFeedURL -string "https://github.com/$repo/releases/latest/download/appcast.xml"
set_key SUPublicEDKey -string "$public_key"
set_key SUEnableInstallerLauncherService -bool YES

# The command-line bundle id lands on the resource bundles too, and SwiftUI then looks for their
# images in the app's own catalog: every OS and launcher icon comes out blank.
for bundle in "$app"/Contents/Resources/*.bundle; do
    name="$(basename "$bundle" .bundle)"
    plutil -replace CFBundleIdentifier -string "io.unom.punktfunk.clone.res.${name//_/.}" "$bundle/Contents/Info.plist"
done

# The FluxArc Filter engine, when NEURAL_ENGINE names the output of native/neural/build.sh.
if [ -n "${NEURAL_ENGINE:-}" ]; then
    ditto "$NEURAL_ENGINE" "$app/Contents/Resources/Neural"
    # SwiftPM bakes the checkout path in; the replacement keeps its length.
    LC_ALL=C perl -pi -e 's/\Q$ENV{HOME}\E/"~" . "\/" x (length($ENV{HOME}) - 1)/ge' "$app/Contents/Resources/Neural/libFluxNeural.dylib"
fi
if LC_ALL=C grep -rqa "$HOME" "$app"; then echo "error: the app still names $HOME" >&2; exit 1; fi

# The helper that keeps AirDrop's radio off during a stream.
radio=io.unom.punktfunk.clone.airdrop
mkdir -p "$app/Contents/Resources/Radio" "$app/Contents/Library/LaunchDaemons"
xcrun clang -O2 -Wall -Werror -arch arm64 -mmacosx-version-min=14.0 native/radio/radio.c \
    -sectcreate __TEXT __info_plist native/radio/Info.plist -o "$app/Contents/Resources/Radio/$radio"
ditto "native/radio/$radio.plist" "$app/Contents/Library/LaunchDaemons/$radio.plist"

# A shipped binary carries the notices of what is linked into it.
notices="$(find "$app/Contents/Resources" -name THIRD-PARTY-NOTICES.txt)"
{ cat tailscale/NOTICES.txt moonlight-NOTICES.txt; printf '\n\n==== Sparkle ====\n\n'; cat "$cache/xcode/SourcePackages/checkouts/Sparkle/LICENSE"; } >> "$notices"

# Inside out; only the app itself gets the app's entitlements.
sparkle="$app/Contents/Frameworks/Sparkle.framework"
for part in "$sparkle"/Versions/B/XPCServices/*.xpc "$sparkle/Versions/B/Updater.app" \
    "$sparkle/Versions/B/Autoupdate" "$sparkle"; do
    codesign --force --sign "$sign_id" --preserve-metadata=entitlements "$part"
done
find "$app/Contents" \( -name '*.appex' -o -name '*.dylib' \) -prune -exec codesign --force --sign "$sign_id" {} \;
codesign --force --sign "$sign_id" --identifier "$radio" --entitlements native/radio/radio.entitlements \
    "$app/Contents/Resources/Radio/$radio"
codesign --force --sign "$sign_id" --entitlements release.entitlements "$app"
codesign --verify --deep --strict "$app"

ditto -c -k --keepParent "$app" "$out/FluxArc.zip"
rm -rf "$app"
"$cache/xcode/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_appcast" --account fluxarc \
    --download-url-prefix "https://github.com/$repo/releases/download/$tag/" "$out"
echo "Built $out. Publish with:"
echo "  gh release create $tag -R $repo --target fluxarc $out/FluxArc.zip $out/appcast.xml"
