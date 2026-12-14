#!/bin/bash
# 渲染入口（参数同 render.mjs）：
#   render/r.sh --shot k2 --at 0.5,1.5   → 输出/预览/k2_0.50.jpg …（at 是镜头内秒数）
#   render/r.sh --shot k2 --clip          → 输出/预览/k2.mp4 + k2_手机预览.mp4（<30MB，可发手机）
#   render/r.sh                           → 输出/星际穿越_无声.mp4、星际穿越.mp4（带配乐）+ 手机预览（全片，只有总控跑）
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"
node "$DIR/render.mjs" "$@"
shot=""; at=0
while [ $# -gt 0 ]; do case "$1" in --shot) shot="$2"; shift;; --at) at=1; shift;; esac; shift; done
[ $at = 1 ] && exit 0
OUT="$DIR/../输出"; MUS="$DIR/../音乐/配乐.wav"
if [ -n "$shot" ]; then src="$OUT/预览/$shot.mp4"; dst="$OUT/预览/${shot}_手机预览.mp4"
else
  src="$OUT/星际穿越_无声.mp4"; dst="$OUT/星际穿越_手机预览.mp4"
  # 全片配乐：音乐/配乐.wav = 第一个视频原曲 0.9–19.6 秒，已做淡入淡出和响度（-14 LUFS）
  if [ -f "$MUS" ]; then
    ffmpeg -y -v error -i "$src" -i "$MUS" -map 0:v -map 1:a -c:v copy -c:a aac -b:a 192k -shortest "$OUT/星际穿越.mp4"
    src="$OUT/星际穿越.mp4"; echo "$src"
  fi
fi
ffmpeg -y -v error -i "$src" -vf scale=1280:-2 -c:v libx264 -crf 24 -preset medium -pix_fmt yuv420p -c:a aac -b:a 128k "$dst"
echo "$dst"
