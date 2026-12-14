#!/bin/bash
# 参考片和我们的画面按同一时刻上下对比：render/对比.sh k2 → 输出/预览/对比/k2_对比.jpg
exec python3 "$(cd "$(dirname "$0")" && pwd)/对比.py" "$@"
