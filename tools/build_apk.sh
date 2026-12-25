#!/usr/bin/env bash
# Builds the signed Android package as dist/hoshi-<version>.apk.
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

flutter build apk --release \
  --build-number="$number" \
  --dart-define=ANILIST_CLIENT_ID="${ANILIST_CLIENT_ID:-}" \
  --dart-define=MAL_CLIENT_ID="${MAL_CLIENT_ID:-}"

mkdir -p ../../dist
cp build/app/outputs/flutter-apk/app-release.apk "../../dist/hoshi-$version.apk"
echo "dist/hoshi-$version.apk"
