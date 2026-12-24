#!/usr/bin/env bash
# Prints the part of CHANGELOG.md about one version: release_notes.sh 1.2.3
set -euo pipefail
notes=$(awk -v heading="## ${1:?version}" '
  $0 == heading { found = 1; next }
  /^## / { found = 0 }
  found' "$(dirname "$0")/../CHANGELOG.md")
[ -n "${notes//[[:space:]]/}" ] || { echo "CHANGELOG.md has no notes for $1" >&2; exit 1; }
echo "$notes"
