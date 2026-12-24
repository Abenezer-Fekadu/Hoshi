#!/usr/bin/env bash
# Rebuilds content/media from scratch. The results are committed, so you only
# need this (and Playwright + ffmpeg) if you change the art.
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
media=../content/media
node render.js "$work"
rm -rf "$media"
mkdir -p "$media/videos"
cp -r "$work/covers" "$work/pages" "$media/"
for n in 1 2 3; do
  l="$work/layers/$n"
  for size in 1280:720 640:360; do
    ffmpeg -y -loglevel error \
      -loop 1 -i "$l/sky.png" -loop 1 -i "$l/hills.png" -loop 1 -i "$l/boat.png" -loop 1 -i "$l/sea.png" \
      -f lavfi -i "aevalsrc='0.06*sin(2*PI*$((98 + n * 22))*t)*(1+sin(2*PI*0.2*t))+0.04*sin(2*PI*$((147 + n * 33))*t)*(1+cos(2*PI*0.13*t))'" \
      -filter_complex "[0][1]overlay=x='-mod(t*24,1280)':y=0[a];[a][2]overlay=x='420+30*sin(t/3)':y='352+9*sin(t*1.7)'[b];[b][3]overlay=x='-mod(t*70,160)':y='6*sin(t)',scale=$size,format=yuv420p[v]" \
      -map '[v]' -map 4:a -t 30 -r 24 -c:v libx264 -preset medium -crf 27 -c:a aac -b:a 64k -movflags +faststart \
      "$media/videos/$n-${size#*:}p.mp4" &
  done
  cat > "$media/videos/$n-en.vtt" <<VTT
WEBVTT

00:01.000 --> 00:05.000
The tide is early tonight.

00:06.500 --> 00:11.000
Then we leave early too.

00:13.000 --> 00:18.000
Keep the light on your left, always.

00:20.000 --> 00:26.000
And if there are two lights?
VTT
  sed -e 's/The tide is early tonight./La marée est en avance ce soir./' \
      -e 's/Then we leave early too./Alors nous partons en avance aussi./' \
      -e 's/Keep the light on your left, always./Garde toujours la lumière à ta gauche./' \
      -e "s/And if there are two lights?/Et s'il y a deux lumières ?/" \
      "$media/videos/$n-en.vtt" > "$media/videos/$n-fr.vtt"
done
wait
