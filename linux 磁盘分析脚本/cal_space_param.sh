#!/bin/bash

# ============================================
# 目录空间占比分析工具（参数版）
# 用法: ./cal_space.sh /path/to/directory
# ============================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# ============================================
# 显示帮助信息
# ============================================
show_help() {
    echo "用法: $0 [目录路径]"
    echo ""
    echo "示例:"
    echo "  $0 /home/docker          # 分析 /home/docker 目录"
    echo "  $0 /var/lib/mysql        # 分析 MySQL 数据目录"
    echo "  $0 .                    # 分析当前目录"
    echo "  $0 -h                   # 显示帮助信息"
    echo ""
    echo "说明:"
    echo "  计算指定目录占整个磁盘分区的空间比例"
    echo "  并显示所有磁盘分区使用情况"
}

# ============================================
# 格式化大小
# ============================================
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

# ============================================
# 显示进度（后台执行 du）
# ============================================
show_progress() {
    local pid=$1
    local spin='-\|/'
    local i=0
    local elapsed=0
    
    while kill -0 $pid 2>/dev/null; do
        i=$(( (i+1) % 4 ))
        elapsed=$((elapsed + 1))
        if [ $((elapsed % 5)) -eq 0 ]; then
            echo -ne "\r${BLUE}⏳${NC} 正在计算... ${spin:$i:1} 已等待 ${elapsed} 秒"
        else
            echo -ne "\r${BLUE}⏳${NC} 正在计算... ${spin:$i:1} "
        fi
        sleep 0.5
    done
    echo -e "\r\033[K"
}

# ============================================
# 主函数
# ============================================
main() {
    # 检查参数
    if [ $# -eq 0 ]; then
        echo -e "${RED}✘ 错误：请指定目录路径${NC}"
        echo ""
        show_help
        exit 1
    fi
    
    if [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
        show_help
        exit 0
    fi
    
    target_dir="$1"
    target_dir="${target_dir%/}"
    
    # 检查目录是否存在
    if [ ! -d "$target_dir" ]; then
        echo -e "${RED}✘ 错误：目录 '$target_dir' 不存在${NC}"
        exit 1
    fi
    
    if [ ! -r "$target_dir" ]; then
        echo -e "${RED}✘ 错误：没有读取权限${NC}"
        exit 1
    fi
    
    # 清屏并显示标题
    clear
    echo -e "${CYAN}╔══════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║${NC}          ${GREEN}目录空间占比分析工具${NC}                    ${CYAN}║${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "${BLUE}目标目录:${NC} $target_dir"
    echo ""
    
    # 显示目录下第一层最大的几个子目录
    echo -e "${BLUE}📂${NC} 目录概览:"
    sub_count=$(ls -1 "$target_dir" 2>/dev/null | wc -l)
    echo -e "  子目录/文件数量: ${YELLOW}$sub_count${NC} 个"
    echo -e "  最大的子目录:"
    du -sh "$target_dir"/* 2>/dev/null | sort -hr | head -5 | while read size path; do
        echo -e "    ${YELLOW}$(basename "$path")${NC}  ${BLUE}$size${NC}"
    done
    echo ""
    
    # 计算目录大小（后台执行）
    temp_file=$(mktemp)
    (du -sk "$target_dir" 2>/dev/null > "$temp_file") &
    du_pid=$!
    
    show_progress $du_pid
    
    # 读取结果
    dir_size_kb=$(cat "$temp_file" 2>/dev/null | awk '{print $1}')
    rm -f "$temp_file"
    [ -z "$dir_size_kb" ] && dir_size_kb=0
    
    # 获取分区信息
    total_kb=$(df -k "$target_dir" | awk 'NR==2 {print $2}')
    used_kb=$(df -k "$target_dir" | awk 'NR==2 {print $3}')
    avail_kb=$(df -k "$target_dir" | awk 'NR==2 {print $4}')
    use_percent=$(df -k "$target_dir" | awk 'NR==2 {print $5}' | sed 's/%//')
    
    # 计算占比
    if [ "$total_kb" -gt 0 ] && [ "$dir_size_kb" -gt 0 ]; then
        percentage=$(awk "BEGIN {printf \"%.2f\", ($dir_size_kb / $total_kb) * 100}")
    else
        percentage="0.00"
    fi
    
    # 格式化
    dir_fmt=$(format_size $dir_size_kb)
    total_fmt=$(format_size $total_kb)
    used_fmt=$(format_size $used_kb)
    avail_fmt=$(format_size $avail_kb)
    
    # ============================================
    # 显示结果
    # ============================================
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
    echo ""
    
    # 进度条
    bar_len=40
    filled=$(awk "BEGIN {printf \"%.0f\", ($percentage / 100) * $bar_len}")
    [ "$filled" -gt "$bar_len" ] && filled=$bar_len
    
    bar=$(printf "█%.0s" $(seq 1 $filled) 2>/dev/null)
    empty=$(printf "░%.0s" $(seq 1 $((bar_len - filled))) 2>/dev/null)
    
    if awk "BEGIN {exit !($percentage >= 90)}"; then
        bar_color="${RED}"
    elif awk "BEGIN {exit !($percentage >= 70)}"; then
        bar_color="${YELLOW}"
    else
        bar_color="${GREEN}"
    fi
    
    echo -e "  ${BLUE}目录占比${NC}      : ${bar_color}[${bar}${empty}] ${percentage}%${NC}"
    echo ""
    
    # ============================================
    # 建议
    # ============================================
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${CYAN}💡${NC} 建议"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    
    if awk "BEGIN {exit !($percentage >= 90)}"; then
        echo -e "${RED}🔴 严重警告：该目录占用了超过 90% 的磁盘空间！${NC}"
        echo -e "${RED}   建议立即清理或扩容！${NC}"
    elif awk "BEGIN {exit !($percentage >= 70)}"; then
        echo -e "${YELLOW}🟡 注意：该目录占用了超过 70% 的磁盘空间${NC}"
        echo -e "${YELLOW}   建议关注磁盘使用情况，提前规划清理或扩容${NC}"
    elif awk "BEGIN {exit !($percentage >= 50)}"; then
        echo -e "${BLUE}🔵 提示：该目录占用了超过 50% 的磁盘空间${NC}"
        echo -e "${BLUE}   建议留意未来增长趋势${NC}"
    else
        echo -e "${GREEN}🟢 磁盘空间使用正常${NC}"
    fi
    echo ""
    
    # ============================================
    # 如果是 MySQL 目录，显示 binlog 信息
    # ============================================
    if echo "$target_dir" | grep -q "mysql"; then
        echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        echo -e "${CYAN}🔍${NC} MySQL binlog 占用情况"
        echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        
        binlog_count=$(find "$target_dir" -maxdepth 1 -name "binlog.*" -type f 2>/dev/null | wc -l)
        if [ "$binlog_count" -gt 0 ]; then
            binlog_size=$(du -sh "$target_dir"/binlog.* 2>/dev/null | awk '{sum+=$1} END {print sum}')
            echo -e "  binlog 文件数量: ${YELLOW}$binlog_count${NC} 个"
            echo -e "  binlog 总大小: ${YELLOW}$binlog_size${NC}"
            echo ""
            echo -e "  最大的 5 个 binlog:"
            ls -lh "$target_dir"/binlog.* 2>/dev/null | sort -k5 -hr | head -5 | while read perm links user group size month day time name; do
                echo -e "    ${YELLOW}$(basename "$name")${NC}  ${BLUE}$size${NC}"
            done
        else
            echo -e "  ${GREEN}未找到 binlog 文件${NC}"
        fi
        echo ""
    fi
    
    # ============================================
    # 显示所有磁盘分区
    # ============================================
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${CYAN}📈${NC} 所有磁盘分区使用情况"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
    df -h
    echo ""
    
    echo -e "${GREEN}✅ 分析完成！${NC}"
}

# ============================================
# 执行
# ============================================
main "$@"
