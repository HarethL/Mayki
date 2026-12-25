#!/bin/bash
# Copyright (c) 2026 Harith Alammash
# Builds dist/Mayki-Transcript.zip. Needs a Mac with Xcode 26. No administrator.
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
codesign --force --sign - "$app"; codesign --verify --strict "$app"
ditto -c -k --keepParent "$app" dist/Mayki-Transcript.zip
