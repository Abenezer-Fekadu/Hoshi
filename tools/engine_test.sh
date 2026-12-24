#!/usr/bin/env bash
# Runs the extension engine tests on Linux or macOS.
#
# `flutter test` does not build native plugins, so this compiles QuickJS once
# and tells jsf where to find it.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
build="$root/build/jsf"
source_dir=$(python3 - "$root/.dart_tool/package_config.json" <<'PY'
import json, sys, urllib.parse
packages = json.load(open(sys.argv[1]))['packages']
uri = next(p['rootUri'] for p in packages if p['name'] == 'jsf')
print(urllib.parse.unquote(uri.removeprefix('file://')) + '/src')
PY
)
cmake -S "$source_dir" -B "$build" -DCMAKE_BUILD_TYPE=Release > /dev/null
cmake --build "$build" -j > /dev/null
library=$(find "$build" -name 'libjsf.so' -o -name 'libjsf.dylib' | head -1)
cd "$root/packages/extension_engine"
JSF_LIBRARY_PATH="$library" flutter test "$@"
