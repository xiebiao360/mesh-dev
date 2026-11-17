#!/usr/bin/env bash
# install.sh —— 安装/更新 mesh-dev 技能到 ~/.agents/skills/mesh-dev
# 用法: ./install.sh [目标目录]   （默认 ~/.agents/skills/mesh-dev）
# 说明: 目标已存在时执行 rsync 式同步（先备份再覆盖技能文件）；不做 git 操作、不删除既有非冲突文件以外内容。
set -euo pipefail

src="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dest="${1:-$HOME/.agents/skills/mesh-dev}"

# 技能本体三件套
skill_parts=(SKILL.md references scripts)

for part in "${skill_parts[@]}"; do
  [[ -e "$src/$part" ]] || { echo "源缺失: $src/$part" >&2; exit 1; }
done

if [[ -d "$dest" && ! -L "$dest" ]]; then
  ts="$(date +%Y%m%d-%H%M%S)"
  backup="$dest.backup-$ts"
  echo "目标已存在，先备份到: $backup"
  cp -a "$dest" "$backup"
fi

mkdir -p "$dest"
for part in "${skill_parts[@]}"; do
  rm -rf "$dest/$part"
  cp -a "$src/$part" "$dest/$part"
done

echo "已安装 mesh-dev 技能到: $dest"
echo "注意: 若有正在运行的会话依赖旧版本，请在专项收口后再执行本安装（见 README「仓库状态」）。"
