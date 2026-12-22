#!/bin/bash

# ============================================
# 目录空间占比分析工具（极简版）
# ============================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

clear

echo -e "${CYAN}╔══════════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║${NC}          ${GREEN}目录空间占比分析工具${NC}                    ${CYAN}║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════════════════╝${NC}"

# 获取用户输入
echo ""
echo -e "${YELLOW}请输入要分析的目录路径：${NC}"
echo -e "${BLUE}（直接回车使用当前目录 ${PWD}）${NC}"
echo -n "> "
read -r target_dir

[ -z "$target_dir" ] && target_dir="$PWD"
target_dir="${target_dir%/}"

if [ ! -d "$target_dir" ]; then
    echo -e "${RED}✘ 目录不存在${NC}"
    exit 1
fi

echo ""
echo -e "${BLUE}目标目录:${NC} $target_dir"
echo ""

# 计算目录大小
echo -e "${BLUE}⏳ 正在计算目录大小...${NC}"
dir_size_kb=$(du -sk "$target_dir" 2>/dev/null | awk '{print $1}')
[ -z "$dir_size_kb" ] && dir_size_kb=0

# 获取分区信息
total_kb=$(df -k "$target_dir" | awk 'NR==2 {print $2}')
used_kb=$(df -k "$target_dir" | awk 'NR==2 {print $3}')
avail_kb=$(df -k "$target_dir" | awk 'NR==2 {print $4}')
use_percent=$(df -k "$target_dir" | awk 'NR==2 {print $5}' | sed 's/%//')

# 计算占比
if [ "$total_kb" -gt 0 ]; then
    percentage=$(awk "BEGIN {printf \"%.2f\", ($dir_size_kb / $total_kb) * 100}")
else
    percentage="0.00"
fi

# 格式化大小
format_size() {
    local size=$1
    if [ "$size" -ge 1073741824 ]; then
        echo "$(awk "BEGIN {printf \"%.2f\", $size/1073741824}") TB"
    elif [ "$size" -ge 1048576 ]; then
        echo "$(awk "BEGIN {printf \"%.2f\", $size/1048576}") GB"
    elif [ "$size" -ge 1024 ]; then
        echo "$(awk "BEGIN {printf \"%.2f\", $size/1024}") MB"
    else
        echo "${size} KB"
    fi
}

dir_fmt=$(format_size $dir_size_kb)
total_fmt=$(format_size $total_kb)
used_fmt=$(format_size $used_kb)
avail_fmt=$(format_size $avail_kb)

# 显示结果
echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}📊${NC} 分析结果"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo -e "  ${BLUE}目录路径${NC}      : $target_dir"
echo -e "  ${BLUE}目录大小${NC}      : ${YELLOW}$dir_fmt${NC}"
echo -e "  ${BLUE}分区总大小${NC}    : $total_fmt"
echo -e "  ${BLUE}分区已用${NC}      : $used_fmt (${use_percent}%)"
echo -e "  ${BLUE}分区可用${NC}      : $avail_fmt"
echo -e "  ${BLUE}目录占比${NC}      : ${YELLOW}${percentage}%${NC}"
echo ""

# 简单进度条
bar_len=40
filled=$(awk "BEGIN {printf \"%.0f\", ($percentage / 100) * $bar_len}")
[ "$filled" -gt "$bar_len" ] && filled=$bar_len
bar=$(printf "█%.0s" $(seq 1 $filled) 2>/dev/null)
empty=$(printf "░%.0s" $(seq 1 $((bar_len - filled))) 2>/dev/null)
echo -e "  ${BLUE}进度${NC}          : [${bar}${empty}] ${percentage}%"
echo ""

# 显示所有磁盘分区
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}📈${NC} 所有磁盘分区使用情况"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
df -h
echo ""

echo -e "${GREEN}✅ 分析完成！${NC}"
