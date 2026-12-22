#!/usr/bin/env bash
# Builds ../TailscaleCore.xcframework: libtailscale at a pinned commit plus udp-bridge.patch.
# Needs Go and Xcode. TSNET_SRC takes a local clone instead of GitHub.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
commit=6e39932
out="${1:-$here/../TailscaleCore.xcframework}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

git clone -q "${TSNET_SRC:-https://github.com/tailscale/libtailscale.git}" "$work/src"
git -C "$work/src" checkout -q "$commit"
git -C "$work/src" apply "$here/udp-bridge.patch"
(cd "$work/src" && go test -run 'TestRelaySurvives|TestUDPBridge' -count=1 .)

libs=()
for arch in arm64 amd64; do
    (cd "$work/src" && MACOSX_DEPLOYMENT_TARGET=14.0 CGO_ENABLED=1 GOARCH=$arch \
        CGO_CFLAGS="-mmacosx-version-min=14.0 -arch ${arch/amd64/x86_64}" \
        CGO_LDFLAGS="-mmacosx-version-min=14.0 -arch ${arch/amd64/x86_64}" \
        go build -trimpath -buildmode=c-archive -o "$work/$arch.a" .)
    libs+=("$work/$arch.a")
done
lipo -create "${libs[@]}" -output "$work/libtailscale-universal.a"
rm -rf "$out"
xcodebuild -create-xcframework -library "$work/libtailscale-universal.a" -output "$out"
