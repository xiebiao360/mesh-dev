#!/usr/bin/env bash
# mesh-log.sh —— mesh.md 状态表的行级更新器（防手改 markdown 错行/误删）
# 用法:
#   mesh-log.sh <mesh.md> add '<整行，以 "| 票号/依赖 |" 开头>'
#   mesh-log.sh <mesh.md> set <票号前缀> <列号1起> <新值...>
#   mesh-log.sh <mesh.md> stamp <票号前缀> <说明...>  # 追加带时间戳日志到 ## 日志
#   mesh-log.sh <mesh.md> list [票号前缀]            # 打印匹配行
#   mesh-log.sh <mesh.md> spawn-add <票号> <agent/session> <attempt目录> <状态> <证据>
# 约定: 票号按行首 "| <票号>/" 或 "| <票号> |" 前缀匹配，取第一个命中表；
#       set 列号按该表表头的第 N 列（1 起，含票号列）。
set -euo pipefail
[[ $# -ge 3 ]] || { sed -n '2,9p' "$0"; exit 64; }
file=$1; cmd=$2; shift 2
[[ -f "$file" ]] || { echo "mesh.md 不存在: $file" >&2; sed -n '2,9p' "$0" >&2; exit 66; }
match_row() { # <票号前缀> -> 行号（0=未命中）
  awk -v key="$1" '
    /^\|/ && $0 ~ ("^\\| ?" key "(/| |\\|)") {print NR; found=1; exit}
    END {if (!found) print 0}
  ' "$file"
}
table_end() { # <起始行号> -> 该表最后一行行号
  awk -v s="$1" '
    NR>s && !/^\|/ {print NR-1; found=1; exit}
    END {if (!found && NR>=s) print NR}
  ' "$file"
}
case "$cmd" in
  add|append)
    row=$1; [[ "$row" == \|* ]] || { echo "行须以 | 开头" >&2; exit 64; }
    key=$(awk -F'|' '{gsub(/^ +| +$/,"",$2); print $2; exit}' <<<"$row")
    key=${key%%/*}
    if [[ -n "$key" ]] && [[ "$(match_row "$key")" != 0 ]]; then
      echo "票号 $key 已存在，用 set 更新" >&2; exit 73
    fi
    first=$(awk '/^\|---/ {print NR; exit}' "$file")
    last=$(table_end "$first")
    awk -v last="$last" -v row="$row" 'NR==last{print; print row; next} {print}' "$file" > "$file.tmp" && mv "$file.tmp" "$file"
    echo "added: $key"
    ;;
  set)
    key=$1; col=$2; shift 2; val=$*
    if [[ ! "$col" =~ ^[0-9]+$ ]]; then
      # 列号也接受表头关键词（如：执行/代码/集成/验收/阻塞），按命中行所在表表头匹配
      ln=$(match_row "$key"); [[ "$ln" != 0 ]] || { echo "未命中票号: $key" >&2; exit 66; }
      hdr=$(awk -v ln="$ln" 'NR<ln {if(/^\|/){if(h=="")h=$0}else h=""} NR==ln{print h; exit}' "$file")
      orig_col="$col"
      col=$(awk -F'|' -v kw="$col" '{for(i=2;i<NF;i++){c=$i;gsub(/^ +| +$/,"",c);if(c==kw||index(c,kw)){print i-1;exit}}}' <<<"$hdr")
      [[ "$col" =~ ^[0-9]+$ ]] || { echo "表头未匹配关键词: $orig_col" >&2; exit 64; }
    fi
    ln=$(match_row "$key"); [[ "$ln" != 0 ]] || { echo "未命中票号: $key" >&2; exit 66; }
    awk -v ln="$ln" -v col="$col" -v val="$val" '
      function setcol(line, n, v,  i, out, parts, m) {
        split(line, parts, "|"); m=length(parts)
        if (n+1 > m) { print "列号越界" > "/dev/stderr"; exit 65 }
        parts[n+1]= " " v " "
        out=parts[1]
        for (i=2;i<=m;i++) out=out "|" parts[i]
        return out
      }
      NR==ln {print setcol($0, col, val); next} {print}
    ' "$file" > "$file.tmp" && mv "$file.tmp" "$file"
    echo "set: $key col=$col"
    ;;
  stamp)
    key=$1; shift; note=$*
    ts=$(date '+%Y-%m-%d %H:%M')
    if ! grep -q '^## 日志' "$file"; then printf '\n## 日志\n' >> "$file"; fi
    printf -- '- %s %s —— %s\n' "$ts" "$key" "$note" >> "$file"
    echo "stamped: $key"
    ;;
  list)
    key=${1:-}
    if [[ -n "$key" ]]; then awk -v key="$key" '/^\|/ && $0 ~ ("^\\| ?" key "(/| |\\|)")' "$file"
    else awk '/^\|/' "$file"; fi
    ;;
  spawn-add)
    ticket=$1; agent=$2; attempt=$3; status=$4; evid=${5:-}
    row="| $ticket | $agent | $attempt | $status | $evid |"
    ln=$(awk '/^## Spawn 登记/{f=1} f&&/^\|---/{print NR; exit}' "$file")
    [[ -n "$ln" ]] || { echo "未找到 Spawn 登记表" >&2; exit 66; }
    last=$(table_end "$ln")
    awk -v last="$last" -v row="$row" 'NR==last{print; print row; next} {print}' "$file" > "$file.tmp" && mv "$file.tmp" "$file"
    echo "spawn-added: $ticket"
    ;;
  *) sed -n '2,9p' "$0"; exit 64 ;;
esac
