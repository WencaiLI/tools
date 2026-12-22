#!/bin/bash

# ============================================
# 目录空间占比分析工具（带折叠版）
# 功能：磁盘分区信息默认折叠，按需展开
# ============================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# ============================================
# 格式化大小
# ============================================
format_size() {
    local size=$1
    if [ -z "$size" ] || [ "$size" -eq 0 ]; then
        echo "0 KB"
    elif [ "$size" -ge 1073741824 ]; then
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
# 获取最满的分区（用于摘要显示）
# ============================================
get_worst_partition() {
    df -h | grep -v "Filesystem" | sort -k5 -r | head -1 | awk '{print $1, $5, $6}'
}

# ============================================
# 获取分区总数
# ============================================
get_partition_count() {
    df -h | grep -v "Filesystem" | wc -l
}

# ============================================
# 检查是否显示展开
# ============================================
check_expand() {
    local input="$1"
    if [ -z "$input" ]; then
        return 1
    fi
    case "$input" in
        y|Y|yes|YES|d|D|show|SHOW|1)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

# ============================================
# 显示磁盘分区（可折叠）
# ============================================
show_partitions() {
    local auto_expand="${1:-0}"
    
    echo ""
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}📈${NC} 所有磁盘分区使用情况"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
    
    local total_count=$(get_partition_count)
    local worst=$(get_worst_partition)
    
    # 显示摘要
    if [ "$total_count" -gt 0 ]; then
        echo -e "  ${BLUE}分区总数:${NC} ${YELLOW}$total_count${NC} 个"
        echo -e "  ${BLUE}最满分区:${NC} ${RED}$worst${NC}"
    fi
    echo ""
    
    # 判断是否自动展开或用户选择
    if [ "$auto_expand" -eq 1 ]; then
        # 参数模式：直接展开
        echo -e "${CYAN}▼ 分区详情:${NC}"
        echo ""
        df -h | while read line; do
            if echo "$line" | grep -q "Filesystem"; then
                echo -e "${BLUE}$line${NC}"
            else
                # 高亮使用率超过 80% 的行
                use=$(echo "$line" | awk '{print $5}' | sed 's/%//')
                if [ -n "$use" ] && [ "$use" -ge 80 ] 2>/dev/null; then
                    echo -e "${RED}$line${NC}"
                elif [ -n "$use" ] && [ "$use" -ge 60 ] 2>/dev/null; then
                    echo -e "${YELLOW}$line${NC}"
                else
                    echo "$line"
                fi
            fi
        done
        return
    fi
    
    # 交互模式：询问是否展开
    echo -n -e "${YELLOW}是否展开查看详细分区信息？ [y/N]:${NC} "
    read -r expand_input
    
    if check_expand "$expand_input"; then
        echo ""
        echo -e "${CYAN}▼ 分区详情:${NC}"
        echo ""
        df -h | while read line; do
            if echo "$line" | grep -q "Filesystem"; then
                echo -e "${BLUE}$line${NC}"
            else
                use=$(echo "$line" | awk '{print $5}' | sed 's/%//')
                if [ -n "$use" ] && [ "$use" -ge 80 ] 2>/dev/null; then
                    echo -e "${RED}$line${NC}"
                elif [ -n "$use" ] && [ "$use" -ge 60 ] 2>/dev/null; then
                    echo -e "${YELLOW}$line${NC}"
                else
                    echo "$line"
                fi
            fi
        done
    else
        echo ""
        echo -e "${BLUE}▶${NC} 分区信息已折叠（输入 y 可展开查看）"
    fi
    echo ""
}

# ============================================
# 分析单个目录
# ============================================
analyze_dir() {
    local target_dir="$1"
    local is_quiet="${2:-0}"
    target_dir="${target_dir%/}"
    
    if [ ! -d "$target_dir" ]; then
        echo -e "${RED}✘ 错误：目录 '$target_dir' 不存在${NC}"
        return 1
    fi
    
    if [ ! -r "$target_dir" ]; then
        echo -e "${RED}✘ 错误：没有读取权限${NC}"
        return 1
    fi
    
    if [ "$is_quiet" -eq 0 ]; then
        echo ""
        echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        echo -e "${BLUE}📂 正在分析:${NC} $target_dir"
        echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        echo ""
        
        sub_count=$(ls -1 "$target_dir" 2>/dev/null | wc -l)
        echo -e "${BLUE}  子目录/文件数量:${NC} ${YELLOW}$sub_count${NC} 个"
        
        echo -e "${BLUE}  最大的子目录:${NC}"
        du -sh "$target_dir"/* 2>/dev/null | sort -hr | head -3 | while read size path; do
            echo -e "    ${YELLOW}$(basename "$path")${NC}  ${BLUE}$size${NC}"
        done
        echo ""
        
        echo -e "${BLUE}⏳${NC} 正在计算大小..."
    fi
    
    dir_size_kb=$(du -sk "$target_dir" 2>/dev/null | awk '{print $1}')
    [ -z "$dir_size_kb" ] && dir_size_kb=0
    
    total_kb=$(df -k "$target_dir" | awk 'NR==2 {print $2}')
    used_kb=$(df -k "$target_dir" | awk 'NR==2 {print $3}')
    avail_kb=$(df -k "$target_dir" | awk 'NR==2 {print $4}')
    use_percent=$(df -k "$target_dir" | awk 'NR==2 {print $5}' | sed 's/%//')
    
    if [ "$total_kb" -gt 0 ] && [ "$dir_size_kb" -gt 0 ]; then
        percentage=$(awk "BEGIN {printf \"%.2f\", ($dir_size_kb / $total_kb) * 100}")
    else
        percentage="0.00"
    fi
    
    dir_fmt=$(format_size $dir_size_kb)
    total_fmt=$(format_size $total_kb)
    used_fmt=$(format_size $used_kb)
    avail_fmt=$(format_size $avail_kb)
    
    echo ""
    echo -e "${GREEN}📊 分析结果${NC}"
    echo -e "${CYAN}──────────────────────────────────────────────────────────${NC}"
    echo -e "  ${BLUE}目录路径${NC}      : $target_dir"
    echo -e "  ${BLUE}目录大小${NC}      : ${YELLOW}$dir_fmt${NC}"
    echo -e "  ${BLUE}分区总大小${NC}    : $total_fmt"
    echo -e "  ${BLUE}分区已用${NC}      : $used_fmt (${use_percent}%)"
    echo -e "  ${BLUE}分区可用${NC}      : $avail_fmt"
    
    bar_len=30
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
    echo -e "${CYAN}──────────────────────────────────────────────────────────${NC}"
    
    if awk "BEGIN {exit !($percentage >= 90)}"; then
        echo -e "${RED}🔴 警告：占比超过 90%！建议立即清理或扩容${NC}"
    elif awk "BEGIN {exit !($percentage >= 70)}"; then
        echo -e "${YELLOW}🟡 注意：占比超过 70%，建议关注磁盘使用情况${NC}"
    elif awk "BEGIN {exit !($percentage >= 50)}"; then
        echo -e "${BLUE}🔵 提示：占比超过 50%，留意未来增长趋势${NC}"
    else
        echo -e "${GREEN}🟢 磁盘空间使用正常${NC}"
    fi
    
    echo ""
    
    # 显示折叠的磁盘分区
    show_partitions "$is_quiet"
    
    return 0
}

# ============================================
# 交互模式
# ============================================
interactive_mode() {
    local history=()
    
    clear
    echo -e "${CYAN}╔══════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║${NC}          ${GREEN}目录空间占比分析工具${NC}                    ${CYAN}║${NC}"
    echo -e "${CYAN}║${NC}         ${BLUE}输入目录路径分析 | exit 退出${NC}              ${CYAN}║${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "${BLUE}提示：${NC}直接输入目录路径进行分析，输入 ${YELLOW}exit${NC} 退出"
    echo -e "${BLUE}      ${NC}磁盘分区信息默认折叠，分析后输入 ${YELLOW}y${NC} 可展开查看"
    echo ""
    
    while true; do
        if [ ${#history[@]} -gt 0 ]; then
            echo -e "${BLUE}📋 已分析 ${#history[@]} 个目录${NC}"
        fi
        
        echo -n -e "${YELLOW}请输入目录路径:${NC} "
        read -r target_dir
        
        if [ -z "$target_dir" ]; then
            continue
        fi
        
        if [ "$target_dir" = "exit" ] || [ "$target_dir" = "quit" ] || [ "$target_dir" = "q" ]; then
            echo ""
            echo -e "${GREEN}👋 已退出，共分析了 ${#history[@]} 个目录${NC}"
            if [ ${#history[@]} -gt 0 ]; then
                echo ""
                echo -e "${BLUE}分析过的目录:${NC}"
                for dir in "${history[@]}"; do
                    echo -e "  ${YELLOW}•${NC} $dir"
                done
            fi
            echo ""
            break
        fi
        
        if [[ "$target_dir" == "~"* ]]; then
            target_dir="${target_dir/#\~/$HOME}"
        fi
        
        analyze_dir "$target_dir" 0
        
        if [ $? -eq 0 ]; then
            history+=("$target_dir")
        fi
        
        echo -e "${CYAN}──────────────────────────────────────────────────────────${NC}"
        echo ""
    done
}

# ============================================
# 显示帮助
# ============================================
show_help() {
    echo "用法:"
    echo "  $0                    # 进入连续交互模式（分区信息折叠）"
    echo "  $0 /path/to/dir       # 直接分析指定目录（分区信息自动展开）"
    echo "  $0 -h / --help        # 显示帮助信息"
    echo ""
    echo "交互模式说明:"
    echo "  分析完成后会显示分区摘要，输入 y 可展开查看详细分区信息"
    echo "  输入 exit 退出程序"
}

# ============================================
# 主函数
# ============================================
main() {
    if [ $# -eq 0 ]; then
        interactive_mode
        return
    fi
    
    if [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
        show_help
        return
    fi
    
    local target_dir="$1"
    target_dir="${target_dir%/}"
    
    if [[ "$target_dir" == "~"* ]]; then
        target_dir="${target_dir/#\~/$HOME}"
    fi
    
    clear
    echo -e "${CYAN}╔══════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║${NC}          ${GREEN}目录空间占比分析工具${NC}                    ${CYAN}║${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════════════════╝${NC}"
    
    # 参数模式：自动展开分区
    analyze_dir "$target_dir" 1
}

# ============================================
# 执行
# ============================================
main "$@"
