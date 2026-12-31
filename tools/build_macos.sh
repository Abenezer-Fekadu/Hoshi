#!/usr/bin/env bash
# Builds Hoshi for Macs in dist, for Apple and Intel processors in one file.
#
# It is signed for no one in particular, because Apple's certificates cost
# money, so macOS asks people to allow it once. Needs Flutter and Xcode.
# ANILIST_CLIENT_ID and MAL_CLIENT_ID are optional, as in build_apk.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(sed -nE 's/^version: ([0-9]+\.[0-9]+\.[0-9]+)$/\1/p' apps/hoshi/pubspec.yaml)
[ -n "$version" ] || { echo "The version in pubspec.yaml must look like 1.2.3" >&2; exit 1; }

(cd apps/hoshi && flutter build macos --release \
  --dart-define=ANILIST_CLIENT_ID="${ANILIST_CLIENT_ID:-}" \
  --dart-define=MAL_CLIENT_ID="${MAL_CLIENT_ID:-}")

work=build/macos-package
rm -rf "$work"
mkdir -p "$work" dist
cp -R apps/hoshi/build/macos/Build/Products/Release/hoshi.app "$work/Hoshi.app"
codesign --force --deep --sign - --entitlements apps/hoshi/macos/Runner/Release.entitlements "$work/Hoshi.app"
codesign --verify --deep --strict "$work/Hoshi.app"
lipo -info "$work/Hoshi.app/Contents/MacOS/hoshi"
ln -s /Applications "$work/Applications"
hdiutil create -volname Hoshi -srcfolder "$work" -format UDZO -ov "dist/hoshi-$version-macos.dmg"
ls -l dist
