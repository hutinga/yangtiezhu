#!/bin/sh
# Build a universal component installer entirely from the public source and art.
set -eu
cd "$(dirname "$0")/.."
export MACOSX_DEPLOYMENT_TARGET=13.0
mkdir -p build
stage=$(mktemp -d "$PWD/build/pkg.XXXXXX")
trap 'rm -rf "$stage"' EXIT
app="$stage/root/杨铁柱.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
cp Resources/* LICENSE ASSETS.md "$app/Contents/Resources/"
for arch in arm64 x86_64; do
    xcrun swiftc -O -target "${arch}-apple-macosx13.0" -module-name yangtiezhu \
        -file-prefix-map "$PWD"=. Sources/*.swift -o "$stage/$arch"
done
exe="$app/Contents/MacOS/yangtiezhu"
lipo -create "$stage/arm64" "$stage/x86_64" -output "$exe"
lipo "$exe" -verify_arch arm64 x86_64
xattr -cr "$app"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
# A fixed install location prevents Installer from upgrading an unrelated local build in place.
pkgbuild --analyze --root "$stage/root" "$stage/components.plist"
/usr/libexec/PlistBuddy -c 'Set :0:BundleIsRelocatable false' "$stage/components.plist"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)
pkgbuild --root "$stage/root" --component-plist "$stage/components.plist" --install-location /Applications \
    --ownership recommended --identifier org.yangtiezhu.cat.installer --version "$version" build/yangtiezhu-macos-universal.pkg
