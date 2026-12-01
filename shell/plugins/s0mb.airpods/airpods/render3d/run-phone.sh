#!/bin/bash
# Render the handoff clips (phone-in, phone-out, laptop-in), crop each device's
# clips to the union of their alpha, encode animated WebP + end stills.
set -eu
R="$(cd "$(dirname "$0")" && pwd)"
O="$R/../clips3d"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
ln -s "$R/.." "$W/airpods"; cp "$R/phone-shell.qml" "$W/shell.qml"; cp "$R/phone-clips.js" "$W/"
for k in phone-in phone-out laptop-in; do rm -rf "$R/out/$k"; mkdir -p "$R/out/$k"; done
OUT="$R/out" timeout 900 qs -p "$W" > "$R/log-phone.txt" 2>&1

# encode <height> <clip...>: one crop box per device so it never jumps between clips
encode() {
  local h=$1; shift
  local files=() k
  for k in "$@"; do files+=("$R"/out/$k/*.png); done
  read w hh x y <<<"$(magick "${files[@]}" -background none -layers merge -trim -format '%w %h %X %Y' info: | tr -d '+')"
  local p=12; w=$((w+2*p)); hh=$((hh+2*p)); x=$((x-p)); y=$((y-p))
  echo "crop $* $w:$hh:$x:$y"
  for k in "$@"; do
    ffmpeg -v error -y -framerate 60 -i "$R/out/$k/%04d.png" \
      -vf "crop=$w:$hh:$x:$y,scale=-2:$h:flags=lanczos,format=rgba" \
      -c:v libwebp_anim -lossless 0 -quality 92 -compression_level 5 -loop 1 "$O/$k.webp"
    echo "ok $k $(ls "$R/out/$k" | wc -l) frames $(du -h "$O/$k.webp" | cut -f1)"
  done
  CROP="${w}x${hh}+${x}+${y}"
}
encode 300 phone-in phone-out
magick "$(ls "$R"/out/phone-in/*.png | tail -1)" -crop "$CROP" +repage -filter Lanczos -resize x300 "$O/still-phone.png"
encode 200 laptop-in
magick "$(ls "$R"/out/laptop-in/*.png | tail -1)" -crop "$CROP" +repage -filter Lanczos -resize x200 "$O/still-laptop.png"
rm -rf "$R/out/phone-in" "$R/out/phone-out" "$R/out/laptop-in"
echo ALL_DONE
