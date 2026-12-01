#!/bin/bash
# Render every clip, encode to animated WebP, drop the PNG frames.
set -u
R="$(cd "$(dirname "$0")" && pwd)"   # run: ln -s .. airpods; OUT frames go to ./out
keys="intro idle-in idle-L idle-R idle-LR $(for a in in L R LR; do for b in in L R LR; do [ $a != $b ] && echo $a-to-$b; done; done) close-in close-L close-R close-LR"
for k in $keys; do
  if [ ! -f $R/out/$k/0000.png ] || [ $k != intro -a $k != idle-LR ]; then
    rm -rf $R/out/$k; mkdir -p $R/out/$k
    ONLY=$k OUT=$R/out timeout 900 qs -p $R > $R/log-$k.txt 2>&1
  fi
  ffmpeg -v error -y -framerate 60 -i $R/out/$k/%04d.png \
    -vf "crop=1760:1750:272:20,scale=-2:460:flags=lanczos,format=rgba" \
    -c:v libwebp_anim -lossless 0 -quality 92 -compression_level 5 -loop 0 $O/$k.webp \
    && echo "ok $k $(ls $R/out/$k | wc -l) frames $(du -h $O/$k.webp | cut -f1)" || echo "FAIL $k"
  rm -rf $R/out/$k
done
echo ALL_DONE
