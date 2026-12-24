#!/bin/bash
# Copyright (c) 2026 Harith Alammash
# Builds dist/Mayki.app and dist/Mayki-mac.zip. Needs a Mac with Xcode 26 or later. No administrator.
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release --product Mayki --arch arm64 --arch x86_64
bin=$(swift build -c release --product Mayki --arch arm64 --arch x86_64 --show-bin-path)/Mayki
rm -rf dist; app=dist/Mayki.app; mkdir -p $app/Contents/MacOS $app/Contents/Resources dist/Mayki.iconset
cp "$bin" $app/Contents/MacOS/Mayki; strip -x $app/Contents/MacOS/Mayki
cp app/Info.plist $app/Contents/Info.plist; cp ../LICENSE $app/Contents/Resources/LICENSE
for s in 16 32 128 256 512; do
  sips -z $s $s app/icon.png --out dist/Mayki.iconset/icon_${s}x${s}.png >/dev/null
  sips -z $((s*2)) $((s*2)) app/icon.png --out dist/Mayki.iconset/icon_${s}x${s}@2x.png >/dev/null
done
iconutil -c icns dist/Mayki.iconset -o $app/Contents/Resources/Mayki.icns; rm -r dist/Mayki.iconset
# "-" is an ad-hoc signature: it proves the file is whole, not who made it. A Developer ID goes in SIGN_AS.
if [ "${SIGN_AS:--}" = - ]; then codesign --force --sign - $app; else codesign --force --options runtime --timestamp --entitlements app/Mayki.entitlements --sign "$SIGN_AS" $app; fi
codesign --verify --strict --verbose=2 $app
lipo -archs $app/Contents/MacOS/Mayki
ditto -c -k --keepParent $app dist/Mayki-mac.zip
(cd dist && shasum -a 256 Mayki-mac.zip | tee Mayki-mac.zip.sha256)
