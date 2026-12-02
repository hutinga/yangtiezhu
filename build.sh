#!/bin/sh
set -eu
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=13.0
app=build/Mili.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
cp Resources/* LICENSE ASSETS.md "$app/Contents/Resources/"
xcrun swiftc -O Sources/*.swift -o "$app/Contents/MacOS/Mili"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
printf '%s\n' "Built $app"
