#!/bin/bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
mlx=${MLX_DLSS_PATH:?set MLX_DLSS_PATH to an MLX-DLSS checkout built with swift build -c release}
out=${1:?usage: build.sh OUTPUT_DIR}
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
built="$mlx/.build/release"
mkdir -p "$out"
printf '_flux_neural_%s\n' create warm infer memory destroy > "$out/exports"
xcrun swiftc -emit-library -module-name FluxNeural -parse-as-library -swift-version 5 -O \
  -target arm64-apple-macos26.0 -I "$built" \
  -I "$mlx/.build/checkouts/mlx-swift/Source/Cmlx/include" \
  -I "$mlx/.build/checkouts/swift-numerics/Sources/_NumericsShims/include" \
  "$here/FluxNeural.swift" \
  "$built"/{Cmlx,ComplexModule,DLSSCore,DLSSMLX,MLX,MLXNN,Numerics,RealModule,_NumericsShims}.o \
  -framework Metal -framework Accelerate -framework Foundation -framework CoreVideo -framework IOSurface -lc++ \
  -Xlinker -install_name -Xlinker @rpath/libFluxNeural.dylib \
  -Xlinker -exported_symbols_list -Xlinker "$out/exports" -Xlinker -dead_strip \
  -o "$out/libFluxNeural.dylib"
rm "$out/exports"
cp "$built/mlx.metallib" "$out/mlx.metallib"
ls -lh "$out"
