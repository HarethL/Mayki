#!/bin/bash
# Copyright (c) 2026 Harith Alammash
# Builds dist/Mayki-Transcript.zip. Needs a Mac with Xcode 26 and its Metal toolchain
# (xcodebuild -downloadComponent MetalToolchain). No administrator.
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release --arch arm64 --product MaykiTranscript; bin=$(swift build -c release --arch arm64 --show-bin-path)
rm -rf dist; app="dist/Mayki Transcript.app"; mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" dist/Mayki.iconset
cp "$bin/MaykiTranscript" "$app/Contents/MacOS/"; cp app/Info.plist "$app/Contents/"; cp ../../LICENSE "$app/Contents/Resources/"
for s in 16 32 128 256 512; do
  sips -z $s $s ../../mac/app/icon.png --out dist/Mayki.iconset/icon_${s}x${s}.png >/dev/null
  sips -z $((s*2)) $((s*2)) ../../mac/app/icon.png --out dist/Mayki.iconset/icon_${s}x${s}@2x.png >/dev/null
done
iconutil -c icns dist/Mayki.iconset -o "$app/Contents/Resources/Mayki.icns"; rm -r dist/Mayki.iconset
BUILD_DIR="$PWD/.build" bash .build/checkouts/speech-swift/scripts/build_mlx_metallib.sh release
gpu="$app/Contents/Resources/mlx-swift_Cmlx.bundle/Contents"; mkdir -p "$gpu/Resources"
cp "$bin/mlx.metallib" "$gpu/Resources/default.metallib"
printf '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>mlx-swift.Cmlx.resources</string><key>CFBundlePackageType</key><string>BNDL</string></dict></plist>' > "$gpu/Info.plist"
for d in speech-swift mlx-swift swift-transformers swift-jinja swift-collections swift-numerics swift-crypto swift-asn1 yyjson EventSource swift-huggingface; do
  for l in .build/checkouts/$d/LICENSE*; do [ -f "$l" ] && cp "$l" "$app/Contents/Resources/$(basename "$l" .txt)-$d.txt"; done
done
codesign --force --sign - "$gpu/.."; codesign --force --sign - "$app"; codesign --verify --strict "$app"
ditto -c -k --keepParent "$app" dist/Mayki-Transcript.zip
