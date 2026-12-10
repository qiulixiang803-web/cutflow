#!/bin/zsh
# 本机转写(免费、不上传)。
# 用法: transcribe.sh <输入文件夹(含 mp4/mov/m4v,可以是链接)> <输出文件夹>
# 产物: <输出>/audio/*.m4a、<输出>/transcript/*.{json,srt,txt,...}
# 配置.json 可选: 转写模型 / 转写模型本地路径 / 转写模型镜像(如 https://hf-mirror.com)
set -e
export PATH="$HOME/.local/bin:/opt/homebrew/bin:$PATH"
SRC="$1"; OUT="$2"
[ -d "$SRC" ] || { echo "输入文件夹不存在: $SRC"; exit 2; }
[ -n "$OUT" ] || { echo "缺少输出文件夹"; exit 2; }
mkdir -p "$OUT/audio" "$OUT/transcript"
ROOT="$(cd "${0:A:h}/../.." && pwd)"
cd "$ROOT"

MODEL="$(python3 -I -c "import json,os;from pathlib import Path;c=json.load(open('配置.json')) if Path('配置.json').exists() else {};print(c.get('转写模型') or 'mlx-community/whisper-large-v3-turbo')")"
LOCAL="$(python3 -I -c "import json,os;from pathlib import Path;c=json.load(open('配置.json')) if Path('配置.json').exists() else {};print(os.path.expanduser(c.get('转写模型本地路径') or ''))")"
MIRROR="$(python3 -I -c "import json;from pathlib import Path;c=json.load(open('配置.json')) if Path('配置.json').exists() else {};print((c.get('转写模型镜像') or '').rstrip('/'))")"

if [ -n "$LOCAL" ] && [ -e "$LOCAL" ]; then
  MODEL="$LOCAL"
  export HF_HUB_OFFLINE=1
  unset ALL_PROXY all_proxy HTTPS_PROXY https_proxy HTTP_PROXY http_proxy
  echo "[$(date +%T)] 使用本地转写模型: $MODEL"
elif [ -n "$MIRROR" ]; then
  export HF_ENDPOINT="$MIRROR"
  echo "[$(date +%T)] 转写模型镜像: $HF_ENDPOINT"
fi

# Hub 缓存已有则离线跑,避开代理/证书问题
HF_CACHE="${HF_HUB_CACHE:-${HF_HOME:-$HOME/.cache/huggingface}/hub}"
slug="models--${MODEL//\//--}"
if [[ "$MODEL" != /* ]] && [ -d "$HF_CACHE/$slug/snapshots" ]; then
  export HF_HUB_OFFLINE=1
  unset ALL_PROXY all_proxy HTTPS_PROXY https_proxy HTTP_PROXY http_proxy
fi

for f in "$SRC"/*.(mp4|MP4|mov|MOV|m4v|M4V)(N); do
  name="${f:t:r}"
  a="$OUT/audio/$name.m4a"
  [ -f "$a" ] || ffmpeg -nostdin -loglevel error -y -i "$f" -vn -ac 1 -ar 16000 -c:a aac -b:a 32k "$a"
  if [ ! -f "$OUT/transcript/$name.json" ]; then
    echo "[$(date +%T)] 转写 $name"
    set +e
    out="$(mlx_whisper "$a" --model "$MODEL" --language zh \
      --initial-prompt "以下是普通话的讲解，使用简体中文和标点。" \
      --condition-on-previous-text False \
      --output-format all --output-dir "$OUT/transcript" --output-name "$name" --verbose False 2>&1)"
    rc=$?
    set -e
    echo "$out"
    if [ $rc -ne 0 ] || [ ! -s "$OUT/transcript/$name.json" ]; then
      low="$(echo "$out" | tr '[:upper:]' '[:lower:]')"
      if echo "$low" | grep -Eq 'localentrynotfound|connecterror|huggingface|hf_hub|ssl|certificate|eof occurred|download|connection'; then
        echo "[$(date +%T)] 转写失败(模型下载失败):$name — 可在配置.json 设 转写模型镜像 或 转写模型本地路径 后重试"
      else
        echo "[$(date +%T)] 转写失败(识别失败):$name — 看上面 mlx_whisper 报错"
      fi
      exit 1
    fi
  fi
done
echo "[$(date +%T)] DONE"
