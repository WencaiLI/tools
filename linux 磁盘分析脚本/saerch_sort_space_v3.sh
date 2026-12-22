#!/bin/bash

# ============================================
# 目录搜索与空间汇总工具
# 功能：搜索包含关键词的目录，计算大小并排序
# 用法：./search_sort_space.sh [搜索路径] [关键词] [深度]
# ============================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m'

# ============================================
# 显示帮助
# ============================================
show_help() {
    echo "用法:"
    echo "  $0 [搜索路径] [关键词] [深度]       # 搜索包含关键词的目录"
    echo "  $0 -h / --help                      # 显示帮助信息"
    echo ""
    echo "参数说明:"
    echo "  搜索路径   : 开始搜索的目录路径（默认当前目录）"
    echo "  关键词     : 要搜索的目录名关键词（必填）"
    echo "  深度       : 搜索目录深度（默认 5 层，0 表示无限制）"
    echo ""
    echo "示例:"
    echo "  $0 / docker                        # 在 / 下搜索包含 'docker' 的目录，深度5层"
    echo "  $0 / mysql 0                       # 在 / 下搜索包含 'mysql' 的目录，无限制深度"
    echo "  $0 / mysql 3                       # 在 / 下搜索包含 'mysql' 的目录，深度3层"
    echo "  $0 /var/lib mysql 2                # 在 /var/lib 下搜索包含 'mysql' 的目录"
    echo "  $0 . log 2                         # 当前目录下搜索包含 'log' 的目录"
    echo ""
    echo "交互模式:"
    echo "  $0                                # 无参数时进入交互模式"
}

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
# 检查目录是否存在
# ============================================
check_dir() {
    local dir_path="$1"
    
    # 特殊处理：如果是 "/" 直接返回存在
    if [ "$dir_path" = "/" ]; then
        return 0
    fi
    
    if [ ! -d "$dir_path" ]; then
        return 1
    fi
    return 0
}

# ============================================
# 获取目录层级深度（用于显示）
# ============================================
get_depth_display() {
    local depth="$1"
    if [ "$depth" -eq 0 ]; then
        echo "无限制"
    else
        echo "${depth} 层"
    fi
}

# ============================================
# 搜索并汇总目录
# ============================================
search_and_summary() {
    local search_path="$1"
    local keyword="$2"
    local max_depth="${3:-5}"  # 默认 5 层
    
    # 处理空参数
    if [ -z "$search_path" ]; then
        search_path="$PWD"
    fi
    
    # 检查搜索路径
    if ! check_dir "$search_path"; then
        echo -e "${RED}✘ 错误：搜索路径 '$search_path' 不存在${NC}"
        return 1
    fi
    
    if [ ! -r "$search_path" ]; then
        echo -e "${RED}✘ 错误：没有读取权限${NC}"
        return 1
    fi
    
    if [ -z "$keyword" ]; then
        echo -e "${RED}✘ 错误：关键词不能为空${NC}"
        return 1
    fi
    
    echo ""
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}🔍 搜索配置${NC}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "  ${BLUE}搜索路径:${NC} $search_path"
    echo -e "  ${BLUE}关键词:${NC}   ${YELLOW}$keyword${NC}"
    echo -e "  ${BLUE}搜索深度:${NC} ${YELLOW}$(get_depth_display $max_depth)${NC}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
    
    # 构建 find 命令
    local find_cmd="find \"$search_path\""
    
    # 添加深度限制（0 表示无限制，不加 -maxdepth）
    if [ "$max_depth" -ne 0 ] && [ "$max_depth" -gt 0 ]; then
        find_cmd="$find_cmd -maxdepth $max_depth"
    fi
    
    # 添加目录类型和名称匹配
    find_cmd="$find_cmd -type d -name \"*$keyword*\""
    
    # 排除隐藏目录
    find_cmd="$find_cmd 2>/dev/null | grep -v \"/\\.\" | sort"
    
    echo -e "${BLUE}⏳${NC} 正在搜索匹配的目录..."
    echo ""
    
    # 执行搜索
    local matched_dirs=()
    while IFS= read -r dir; do
        [ -n "$dir" ] && matched_dirs+=("$dir")
    done < <(eval "$find_cmd")
    
    local total_count=${#matched_dirs[@]}
    
    if [ "$total_count" -eq 0 ]; then
        echo -e "${YELLOW}⚠ 未找到包含 '$keyword' 的目录${NC}"
        return 0
    fi
    
    echo -e "${GREEN}✓${NC} 找到 ${YELLOW}$total_count${NC} 个匹配的目录"
    echo ""
    
    # 计算每个目录的大小
    echo -e "${BLUE}⏳${NC} 正在计算目录大小（这可能需要一些时间）..."
    echo ""
    
    local temp_file=$(mktemp)
    local total_size_kb=0
    local count=0
    
    for dir in "${matched_dirs[@]}"; do
        count=$((count + 1))
        echo -ne "\r  正在处理: ${YELLOW}$count/$total_count${NC}  ${BLUE}$(basename "$dir")${NC}    "
        
        local size_kb=$(du -sk "$dir" 2>/dev/null | awk '{print $1}')
        [ -z "$size_kb" ] && size_kb=0
        
        echo "$size_kb|$dir" >> "$temp_file"
        total_size_kb=$((total_size_kb + size_kb))
    done
    
    echo -e "\r\033[K"
    
    # 按大小排序
    sort -t'|' -k1 -rn "$temp_file" > "${temp_file}.sorted"
    
    # 获取分区信息
    local partition_total_kb=$(df -k "$search_path" | awk 'NR==2 {print $2}')
    local total_size_fmt=$(format_size $total_size_kb)
    local partition_fmt=$(format_size $partition_total_kb)
    
    # 显示结果
    echo ""
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${GREEN}📊 搜索结果汇总${NC}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
    echo -e "  ${BLUE}匹配目录数:${NC} ${YELLOW}$total_count${NC} 个"
    echo -e "  ${BLUE}总大小:${NC}    ${YELLOW}$total_size_fmt${NC}"
    echo -e "  ${BLUE}分区总大小:${NC} $partition_fmt"
    
    if [ "$partition_total_kb" -gt 0 ] && [ "$total_size_kb" -gt 0 ]; then
        local total_percent=$(awk "BEGIN {printf \"%.2f\", ($total_size_kb / $partition_total_kb) * 100}")
        echo -e "  ${BLUE}总占比:${NC}    ${YELLOW}$total_percent%${NC}"
    fi
    
    echo ""
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${CYAN}📋 目录列表（按大小从高到低排序）${NC}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
    
    printf "${BLUE}%-8s  %-12s  %-8s  %s${NC}\n" "序号" "大小" "占比" "目录路径"
    echo -e "${CYAN}──────────────────────────────────────────────────────────────${NC}"
    
    local idx=0
    while IFS='|' read -r size_kb dir_path; do
        [ -z "$size_kb" ] && continue
        idx=$((idx + 1))
        
        local size_fmt=$(format_size $size_kb)
        local percent="0.00"
        if [ "$total_size_kb" -gt 0 ] && [ "$size_kb" -gt 0 ]; then
            percent=$(awk "BEGIN {printf \"%.2f\", ($size_kb / $total_size_kb) * 100}")
        fi
        
        # 前3名加徽章
        if [ $idx -eq 1 ]; then
            printf "${RED}🥇${NC}  ${YELLOW}%-12s${NC}  ${BLUE}%6s%%${NC}  %s\n" "$size_fmt" "$percent" "$dir_path"
        elif [ $idx -eq 2 ]; then
            printf "${YELLOW}🥈${NC}  ${YELLOW}%-12s${NC}  ${BLUE}%6s%%${NC}  %s\n" "$size_fmt" "$percent" "$dir_path"
        elif [ $idx -eq 3 ]; then
            printf "${CYAN}🥉${NC}  ${YELLOW}%-12s${NC}  ${BLUE}%6s%%${NC}  %s\n" "$size_fmt" "$percent" "$dir_path"
        else
            printf "  %-8s  %-12s  %6s%%   %s\n" "$idx" "$size_fmt" "$percent" "$dir_path"
        fi
        
    done < "${temp_file}.sorted"
    
    echo ""
    
    # 统计摘要
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}📈 统计摘要${NC}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    
    if [ "$total_count" -gt 0 ]; then
        local avg_size_kb=$((total_size_kb / total_count))
        echo -e "  ${BLUE}平均大小:${NC} $(format_size $avg_size_kb)"
    fi
    
    head -1 "${temp_file}.sorted" 2>/dev/null | while IFS='|' read -r size_kb dir_path; do
        if [ -n "$size_kb" ] && [ "$size_kb" -gt 0 ]; then
            echo -e "  ${BLUE}最大目录:${NC} ${YELLOW}$(basename "$dir_path")${NC}  ($(format_size $size_kb))"
        fi
    done
    
    tail -1 "${temp_file}.sorted" 2>/dev/null | while IFS='|' read -r size_kb dir_path; do
        if [ -n "$size_kb" ] && [ "$size_kb" -gt 0 ]; then
            echo -e "  ${BLUE}最小目录:${NC} ${YELLOW}$(basename "$dir_path")${NC}  ($(format_size $size_kb))"
        fi
    done
    
    echo ""
    
    # 磁盘分区
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}📈 磁盘分区使用情况${NC}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
    df -h "$search_path"
    echo ""
    
    rm -f "$temp_file" "${temp_file}.sorted"
    echo -e "${GREEN}✅ 搜索完成！${NC}"
}

# ============================================
# 交互模式
# ============================================
interactive_mode() {
    clear
    echo -e "${CYAN}╔══════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║${NC}          ${GREEN}目录搜索与空间汇总工具${NC}                  ${CYAN}║${NC}"
    echo -e "${CYAN}║${NC}         ${BLUE}搜索包含关键词的目录并排序${NC}                ${CYAN}║${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════════════════╝${NC}"
    echo ""
    
    echo -n -e "${YELLOW}请输入搜索路径 (默认当前目录):${NC} "
    read -r search_path
    [ -z "$search_path" ] && search_path="$PWD"
    search_path="${search_path%/}"
    
    echo -n -e "${YELLOW}请输入关键词 (如 docker, mysql, log):${NC} "
    read -r keyword
    if [ -z "$keyword" ]; then
        echo -e "${RED}✘ 关键词不能为空${NC}"
        return
    fi
    
    echo -n -e "${YELLOW}请输入搜索深度 (默认 5, 0 表示无限制):${NC} "
    read -r depth
    [ -z "$depth" ] && depth=5
    
    search_and_summary "$search_path" "$keyword" "$depth"
}

# ============================================
# 主函数
# ============================================
main() {
    # 无参数 -> 交互模式
    if [ $# -eq 0 ]; then
        interactive_mode
        return
    fi
    
    # 帮助
    if [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
        show_help
        return
    fi
    
    # 参数解析
    local search_path="$1"
    local keyword="$2"
    local depth="${3:-5}"  # 默认 5 层
    
    # 展开 ~
    if [[ "$search_path" == "~"* ]]; then
        search_path="${search_path/#\~/$HOME}"
    fi
    
    # 执行搜索
    search_and_summary "$search_path" "$keyword" "$depth"
}

# ============================================
# 执行
# ============================================
main "$@"
