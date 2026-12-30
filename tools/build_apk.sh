#!/usr/bin/env bash
# Builds the signed Android packages in dist: hoshi-<version>.apk for every phone,
# and a small hoshi-<processor>-<version>.apk for each kind of processor.
#
# Needs HOSHI_KEYSTORE (path to the keystore) and HOSHI_KEYSTORE_PASSWORD.
# ANILIST_CLIENT_ID and MAL_CLIENT_ID are optional; without them, people enter
# their own.
set -euo pipefail
cd "$(dirname "$0")/../apps/hoshi"
: "${HOSHI_KEYSTORE:?Set this to the path of the keystore}"
: "${HOSHI_KEYSTORE_PASSWORD:?Set this to its password}"

version=$(sed -nE 's/^version: ([0-9]+\.[0-9]+\.[0-9]+)$/\1/p' pubspec.yaml)
[ -n "$version" ] || { echo "The version in pubspec.yaml must look like 1.2.3" >&2; exit 1; }
# Android only installs a package over one with a lower number.
IFS=. read -r major minor patch <<<"$version"
number=$((major * 1000000 + minor * 1000 + patch))

build() {
  # The packages of one version share its number, or Android would refuse to
  # go from a small one to the one for every phone.
  flutter build apk --release \
    --build-number="$number" \
    --android-project-arg=force-version-code-ignoring-abi=true \
    --dart-define=ANILIST_CLIENT_ID="${ANILIST_CLIENT_ID:-}" \
    --dart-define=MAL_CLIENT_ID="${MAL_CLIENT_ID:-}" "$@"
}

built=build/app/outputs/flutter-apk
rm -rf ../../dist
mkdir -p ../../dist
build
cp "$built/app-release.apk" "../../dist/hoshi-$version.apk"
build --split-per-abi
for processor in arm64-v8a armeabi-v7a x86_64; do
  cp "$built/app-$processor-release.apk" "../../dist/hoshi-$processor-$version.apk"
done
ls -l ../../dist
