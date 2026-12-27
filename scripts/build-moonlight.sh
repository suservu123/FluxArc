#!/bin/sh
# Builds clients/apple/MoonlightCore.xcframework: moonlight-common-c (GPL-3.0), ENet and OpenSSL
# in one static library, arm64 macOS. $MOONLIGHT_SRC names a checkout; without it the commit
# FluxArc ships is fetched.
set -e
cd "$(dirname "$0")/../clients/apple"
export PATH="$PATH:/opt/homebrew/bin"
REV=b9260364ceec3cdf41cd617aab11a7a0bdbdbc6c
SRC=$MOONLIGHT_SRC
if [ -z "$SRC" ]; then
    SRC=$(mktemp -d)/core
    git clone -q https://github.com/moonlight-stream/moonlight-common-c "$SRC"
    git -C "$SRC" checkout -q $REV
    git -C "$SRC" submodule -q update --init --recursive
fi
SSL=/opt/homebrew/opt/openssl@3
B=$(mktemp -d)
cmake -S "$SRC" -B "$B" -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF -DOPENSSL_ROOT_DIR=$SSL \
    -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0 -DCMAKE_POLICY_VERSION_MINIMUM=3.5 > /dev/null
cmake --build "$B" -j8 > /dev/null
libtool -static -o "$B/libMoonlightCore.a" "$B/libmoonlight-common-c.a" "$B/enet/libenet.a" $SSL/lib/libssl.a $SSL/lib/libcrypto.a
rm -rf MoonlightCore.xcframework
xcodebuild -create-xcframework -library "$B/libMoonlightCore.a" -output MoonlightCore.xcframework > /dev/null
cp "$SRC/src/Limelight.h" Sources/CMoonlight/include/
cp "$SRC/LICENSE.txt" Sources/PunktfunkKit/Resources/LICENSE-MOONLIGHT-GPL3.txt
for part in "moonlight-common-c $REV (GPL-3.0, LICENSE-MOONLIGHT-GPL3.txt):" "ENet:$SRC/enet/LICENSE" \
    "nanors:$SRC/nanors/LICENSE" "OpenSSL:$SSL/LICENSE.txt"; do
    printf '\n\n==== %s ====\n\n' "${part%%:*}"
    [ -z "${part#*:}" ] || cat "${part#*:}"
done > moonlight-NOTICES.txt
