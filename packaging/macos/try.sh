#!/usr/bin/env bash
# Opens the disk image, starts Hoshi from it as somebody would who copied it,
# lets it check itself, and takes a picture of the screen. For the build
# machines: try.sh <dmg> <video> <picture>
set -euo pipefail
export HOSHI_CHECK=$TMPDIR/hoshi-check.txt HOSHI_CHECK_VIDEO=$PWD/$2
rm -f "$HOSHI_CHECK"
hdiutil attach -nobrowse -mountpoint "$TMPDIR/hoshi" "$1" >/dev/null
rm -rf "$TMPDIR/Hoshi.app" && cp -R "$TMPDIR/hoshi/Hoshi.app" "$TMPDIR/Hoshi.app"
hdiutil detach "$TMPDIR/hoshi" >/dev/null
"$TMPDIR/Hoshi.app/Contents/MacOS/hoshi" > "$TMPDIR/hoshi-output.txt" 2>&1 &
app=$!
for _ in $(seq 70); do
  sleep 1
  grep -qs '^done' "$HOSHI_CHECK" && break
  kill -0 $app 2>/dev/null || break
done
sleep 3
screencapture -x "$3" || true
alive=no; kill -0 $app 2>/dev/null && alive=yes
kill $app 2>/dev/null || true
cat "$HOSHI_CHECK" 2>/dev/null || true
echo "still running: $alive"
if [ $alive = no ] || ! grep -q '^done: everything works' "$HOSHI_CHECK"; then tail -40 "$TMPDIR/hoshi-output.txt"; exit 1; fi
