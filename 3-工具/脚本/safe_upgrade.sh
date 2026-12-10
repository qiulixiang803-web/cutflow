#!/bin/zsh
# 安全升级:拉取远端更新时,不覆盖用户本地标准 / 配置 / 学习数据 / 业务库 / 参考。
# 用法(项目根目录):
#   zsh 3-工具/脚本/safe_upgrade.sh              # 默认 pull --ff-only origin 当前分支
#   zsh 3-工具/脚本/safe_upgrade.sh origin main  # 指定远端与分支
set -e
cd "${0:A:h}/../.."
REMOTE="${1:-origin}"
BRANCH="${2:-$(git rev-parse --abbrev-ref HEAD)}"
STASH="data/.upgrade_protect_$$"
mkdir -p "$STASH"

protect=(
  "配置.json"
  "2-标准"
  "学习"
  "参考"
  "data/sop.db"
  "data/sop.db-wal"
  "data/sop.db-shm"
)

echo "[upgrade] 备份受保护路径 → $STASH"
for p in "${protect[@]}"; do
  if [ -e "$p" ]; then
    mkdir -p "$STASH/$(dirname "$p")"
    cp -a "$p" "$STASH/$p"
  fi
done

echo "[upgrade] git fetch $REMOTE && merge --ff-only $REMOTE/$BRANCH"
git fetch "$REMOTE"
git merge --ff-only "$REMOTE/$BRANCH"

echo "[upgrade] 还原受保护路径(仓库里的同名文件不会盖掉你的本机版)"
for p in "${protect[@]}"; do
  if [ -e "$STASH/$p" ]; then
    rm -rf "$p"
    mkdir -p "$(dirname "$p")"
    cp -a "$STASH/$p" "$p"
  fi
done
rm -rf "$STASH"
echo "[upgrade] 完成。工具脚本已更新;标准/配置/学习/库/参考仍是你本机的。"
echo "[upgrade] 若上游标准有改进,请人工对比后决定是否合并(不要静默覆盖)。"
