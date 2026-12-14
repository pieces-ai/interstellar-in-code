#!/bin/bash
# 全片 4K：render/4K.sh → 输出/星际穿越_4K.mp4（3840×2160，30 帧，H.264）
#   第一步逐帧渲成无损 PNG：约 22 分钟、约 5GB，先渲最慢的 k2。已有的帧会跳过，断了再跑一次就接着渲；改了镜头要先删掉它的帧。
#   第二步合成：颜色换算成标准 bt709 并写全标记；有 输出/星际穿越.mp4（带配乐的成片）就把声音原样抄过来。
# 用法：render/4K.sh            两步都做
#       render/4K.sh 合成       帧已经齐了，只合成
#   帧放在 FRAMES 指定的文件夹，默认 ~/Library/Caches/星际穿越_4K帧，合成完可以删。
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"; OUT="$DIR/../输出"
FRAMES="${FRAMES:-$HOME/Library/Caches/星际穿越_4K帧}"; DST="${DST:-$OUT/星际穿越_4K.mp4}"
if [ "$1" != 合成 ]; then for s in k2 k1 k3 k4; do node "$DIR/render.mjs" --4k --frames "$FRAMES" --shot $s; done; fi
n=$(ls "$FRAMES" | grep -c '^[0-9]*\.png$'); [ "$n" = 561 ] || { echo "帧不齐：$n / 561"; exit 1; }
A=(); [ -f "$OUT/星际穿越.mp4" ] && A=(-i "$OUT/星际穿越.mp4" -map 0:v -map 1:a -c:a copy)   # 有带配乐的成片就把声音原样抄过来；没有就出无声的
ffmpeg -y -v error -framerate 30 -i "$FRAMES/%04d.png" "${A[@]}" \
  -vf "format=gbrp,zscale=rangein=full:primariesin=709:transferin=709:matrix=709:range=limited:primaries=709:transfer=709:d=error_diffusion,format=yuv420p,setparams=range=tv:colorspace=bt709:color_primaries=bt709:color_trc=bt709" \
  -c:v libx264 -preset slow -crf "${CRF:-15}" -profile:v high -level 5.1 -g 60 -x264-params aq-mode=3 -movflags +faststart "$DST"
ls -la "$DST" | awk '{print $5,$9}'
