#!/usr/bin/env bash
# sys-info.sh — one-shot CPU/RAM/disk snapshot as JSON (sys_info.py port).

set -u

CACHE_FILE="${TMPDIR:-/tmp}/eww_cpu_stat_cache"

cpu_usage() {
    local _ u n s i w irq sirq st g gn total idle t1 i1 dt di usage
    read -r _ u n s i w irq sirq st g gn < /proc/stat
    total=$(( u + n + s + i + w + irq + sirq + st + g + gn ))
    idle=$i
    if [[ -r $CACHE_FILE ]]; then
        read -r t1 i1 < "$CACHE_FILE" || { t1=0; i1=0; }
        dt=$(( total - t1 )); di=$(( idle - i1 ))
        if (( dt > 0 )); then usage=$(( 100 * (dt - di) / dt )); else usage=0; fi
    else
        usage=0
    fi
    printf '%s %s\n' "$total" "$idle" > "$CACHE_FILE" 2>/dev/null || true
    printf '%s' "$usage"
}

cpu_temp() {
    local f label val zone ztype
    for f in /sys/class/hwmon/hwmon*/temp*_input; do
        [[ -r $f ]] || continue
        label="${f%_input}_label"
        [[ -r $label ]] || continue
        read -r label < "$label" || continue
        case "$label" in
            "Package id"*|"Core 0"*|Tctl*|Tccd*)
                read -r val < "$f" 2>/dev/null || continue
                if [[ $val =~ ^[0-9]+$ ]] && (( val > 0 )); then
                    printf '%s' "$(( val / 1000 ))"; return
                fi
                ;;
        esac
    done
    for zone in /sys/class/thermal/thermal_zone*; do
        [[ -r $zone/type && -r $zone/temp ]] || continue
        read -r ztype < "$zone/type" || continue
        case "$ztype" in
            x86_pkg_temp|cpu-thermal|cpu_thermal)
                read -r val < "$zone/temp" 2>/dev/null || continue
                if [[ $val =~ ^[0-9]+$ ]] && (( val > 0 )); then
                    if (( val > 1000 )); then printf '%s' "$(( val / 1000 ))"; else printf '%s' "$val"; fi
                    return
                fi
                ;;
        esac
    done
    printf '0'
}

fmt_kb() {
    awk -v kb="$1" 'BEGIN {
        if (kb >= 1048576) printf "%.1fG", kb/1048576;
        else printf "%.0fM", kb/1024;
    }'
}

fmt_bytes() {
    awk -v b="$1" 'BEGIN {
        if (b >= 1073741824) printf "%.1fG", b/1073741824;
        else printf "%.0fM", b/1048576;
    }'
}

mem_info() {
    local key val total avail used perc
    total=0; avail=0
    while read -r key val _; do
        case "$key" in
            MemTotal:)     total=$val ;;
            MemAvailable:) avail=$val ;;
        esac
        [[ -n $total && -n $avail ]] && (( total > 0 && avail > 0 )) && break
    done < /proc/meminfo
    used=$(( total - avail ))
    if (( total > 0 )); then perc=$(( 100 * used / total )); else perc=0; fi
    printf '%s %s %s %s\n' "$perc" "$(fmt_kb "$used")" "$(fmt_kb "$total")" "$total"
}

disk_info() {
    local total used perc
    read -r total used < <(df -B1 --output=size,used / 2>/dev/null | tail -n1)
    [[ -z $total ]] && total=0
    [[ -z $used ]] && used=0
    if (( total > 0 )); then perc=$(( 100 * used / total )); else perc=0; fi
    printf '%s %s %s\n' "$perc" "$(fmt_bytes "$used")" "$(fmt_bytes "$total")"
}

usage="$(cpu_usage)"
temp="$(cpu_temp)"
read -r mem_perc mem_used mem_total _ _ < <(mem_info)
read -r disk_perc disk_used disk_total < <(disk_info)

jq -cn \
    --argjson cpu_usage "$usage" \
    --argjson cpu_temp "$temp" \
    --argjson mem_perc "$mem_perc" \
    --arg mem_used "$mem_used" --arg mem_total "$mem_total" \
    --argjson disk_perc "$disk_perc" \
    --arg disk_used "$disk_used" --arg disk_total "$disk_total" \
    '{cpu_usage:$cpu_usage, cpu_temp:$cpu_temp,
      mem_perc:$mem_perc, mem_used:$mem_used, mem_total:$mem_total,
      disk_perc:$disk_perc, disk_used:$disk_used, disk_total:$disk_total}'
