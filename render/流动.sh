#!/bin/bash
# 量云/物质的流动速度和方向，参考 vs 我们：render/流动.sh k2（说明见 流动.py 开头）
exec python3 "$(cd "$(dirname "$0")" && pwd)/流动.py" "$@"
