#!/bin/zsh
# 发布上传用:把成片压成临时副本(成片原文件不动)。
# 用法(项目根目录):
#   zsh 3-工具/脚本/compress_for_upload.sh <成片路径> [输出路径]
# 输出:成功时打印副本绝对路径到 stdout;失败非 0。
# 体积 < 配置.发布压副本阈值MB(默认 30)时直接回传原片路径(不重压)。
set -e
export PATH="$HOME/.local/bin:/opt/homebrew/bin:$PATH"
SRC="$1"
[ -f "$SRC" ] || { echo "成片不存在: $SRC" >&2; exit 2; }
ROOT="$(cd "${0:A:h}/../.." && pwd)"
cd "$ROOT"
THRESH="$(python3 -I -c "import json;print(int(json.load(open('配置.json')).get('发布压副本阈值MB') or 30))" 2>/dev/null || echo 30)"
SIZE_MB="$(python3 -I -c "import os;print(os.path.getsize('$SRC')/1e6)")"
OUT="$2"
if [ -z "$OUT" ]; then
  mkdir -p data/tmp
  base="${SRC:t:r}"
  OUT="data/tmp/${base}_upload.mp4"
fi
# 已够小:不重压,原样给上传用
awk -v s="$SIZE_MB" -v t="$THRESH" 'BEGIN{exit !(s+0 < t+0)}' && { print "$(cd "$(dirname "$SRC")" && pwd)/$(basename "$SRC")"; exit 0; }

echo "[$(date +%T)] 成片 ${SIZE_MB}MB ≥ ${THRESH}MB,压临时副本 → $OUT" >&2
ffmpeg -nostdin -y -i "$SRC" \
  -c:v libx264 -preset veryfast -crf 24 -maxrate 5M -bufsize 10M \
  -c:a aac -b:a 128k -movflags +faststart \
  "$OUT" </dev/null
[ -s "$OUT" ] || { echo "压缩失败:没有输出文件" >&2; exit 1; }
print "$(cd "$(dirname "$OUT")" && pwd)/$(basename "$OUT")"
