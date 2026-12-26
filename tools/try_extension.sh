#!/usr/bin/env bash
# Runs an extension against its real site and shows what the app would get.
#
# Usage: tools/try_extension.sh <id> [words to search for]
#        HOSHI_LANGUAGE=fr tools/try_extension.sh <id>
#        HOSHI_SETTINGS='address=http://localhost:25600&apiKey=…' tools/try_extension.sh komga
set -euo pipefail
if [[ $# -eq 0 ]]; then
  echo "Usage: tools/try_extension.sh <id> [words to search for]" >&2
  exit 1
fi
HOSHI_EXTENSION="$1" HOSHI_SEARCH="${*:2}" \
  "$(dirname "$0")/engine_test.sh" test/try_extension.dart | sed -n "s/^Shell: //p"
