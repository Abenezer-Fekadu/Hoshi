#!/usr/bin/env bash
# Starts Hoshi on a screen that nobody sees, lets it check itself, and takes a
# picture of its window. For the build machines: try.sh <picture> <command...>
set -euo pipefail
picture=$1; shift
export DISPLAY=:97 HOSHI_CHECK=${HOSHI_CHECK:-/tmp/hoshi-check.txt} NO_AT_BRIDGE=1
rm -f "$HOSHI_CHECK"
Xvfb :97 -screen 0 1280x800x24 -nolisten tcp >/dev/null 2>&1 &
screen=$!
sleep 2
"$@" > /tmp/hoshi-output.txt 2>&1 &
app=$!
for _ in $(seq 60); do
  sleep 1
  [ -s "$HOSHI_CHECK" ] && grep -q '^done' "$HOSHI_CHECK" && break
  kill -0 $app 2>/dev/null || break
done
sleep 3
import -window root "$picture" || true
alive=no; kill -0 $app 2>/dev/null && alive=yes
kill $app $screen 2>/dev/null || true
cat "$HOSHI_CHECK" 2>/dev/null || true
echo "still running: $alive"
if [ $alive = no ] || ! grep -q '^done: everything works' "$HOSHI_CHECK"; then tail -40 /tmp/hoshi-output.txt; exit 1; fi
