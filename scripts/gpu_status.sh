#!/usr/bin/env bash
# Live load of NVIDIA and Intel GPUs in the terminal, Ctrl+C to leave.
# Usage: scripts/gpu_status.sh [--once]
#
# NVIDIA needs nvidia-smi. Intel needs jq and intel_gpu_top (package
# intel-gpu-tools), which usually works only for root: run with sudo.
set -euo pipefail

INTERVAL=${INTERVAL:-2}
BAR_LENGTH=30
RESET=$'\e[0m'
LINE="─────────────────────────────────────────────"

# to_percent VALUE : a whole number from 0 to 100, or nothing for "[N/A]" and such
to_percent() {
    local value=${1//[[:space:]]/}
    [[ "$value" =~ ^([0-9]+)([.][0-9]+)?$ ]] || return 0
    value=$((10#${BASH_REMATCH[1]}))
    echo "$((value > 100 ? 100 : value))"
}

# show_bar LABEL PERCENT TEXT : one line with a coloured bar
show_bar() {
    local percent=${2:-0} color=$'\e[1;32m' filled bar="" i
    if ((percent > 80)); then
        color=$'\e[1;31m'
    elif ((percent > 50)); then
        color=$'\e[1;33m'
    fi
    filled=$((percent * BAR_LENGTH / 100))
    for ((i = 0; i < BAR_LENGTH; i++)); do
        if ((i < filled)); then bar+="█"; else bar+="░"; fi
    done
    printf ' %-13s: %s[%s]%s %s\n' "$1" "$color" "$bar" "$RESET" "$3"
}

show_nvidia() {
    local fields=index,name,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw,clocks.sm,clocks.mem
    local rows idx name util used total temp power sm mem percent memory
    echo $'\e[1;33mNVIDIA GPUs\e[0m'
    if ! command -v nvidia-smi >/dev/null; then
        echo " nvidia-smi is not installed."
        return 0
    fi
    if ! rows=$(nvidia-smi --query-gpu="$fields" --format=csv,noheader,nounits 2>&1); then
        echo " nvidia-smi failed: ${rows%%$'\n'*}"
        return 0
    fi
    while IFS=, read -r idx name util used total temp power sm mem; do
        [[ -n "$name" ]] || continue
        echo $'\e[1;36m'"[GPU$idx:$name]$RESET"
        percent=$(to_percent "$util")
        show_bar "GPU usage" "$percent" "${percent:-?}%"
        memory=""
        if [[ "$used$total" =~ ^[0-9\ ]+$ ]] && ((total > 0)); then
            memory=$((used * 100 / total))
        fi
        show_bar "Memory usage" "$memory" "${used# }/${total# } MiB"
        echo " Temperature  :$temp °C"
        echo " Power draw   :$power W"
        echo " Core clock   :$sm MHz"
        echo " Memory clock :$mem MHz"
        echo "$LINE"
    done <<<"$rows"
}

# Reads the endless output of "intel_gpu_top -J" that was cut off by a timeout
# and prints its last complete sample.
last_intel_sample() {
    awk '
        /^[[,]*\{/ { sample = ""; inside = 1; sub(/^[[,]*/, "") }
        inside && /^\}/ { last = sample "}"; inside = 0 }
        inside { sample = sample $0 "\n" }
        END { print last }
    '
}

show_intel() {
    local sample engines engine busy percent
    echo $'\e[1;33mIntel GPU\e[0m'
    if ! command -v intel_gpu_top >/dev/null || ! command -v jq >/dev/null; then
        echo " Not shown: install intel-gpu-tools and jq."
        return 0
    fi
    # intel_gpu_top never ends by itself, so the timeout is expected.
    sample=$({ timeout 1.5 intel_gpu_top -J -s 500 2>/dev/null || true; } | last_intel_sample)
    engines=$(jq -r '.engines // {} | to_entries[] | "\(.key)\t\(.value.busy)"' <<<"$sample" 2>/dev/null) || true
    if [[ -z "$engines" ]]; then
        echo " No data. No Intel GPU, or run this script with sudo."
        return 0
    fi
    while IFS=$'\t' read -r engine busy; do
        percent=$(to_percent "$busy")
        show_bar "$engine" "$percent" "${percent:-?}%"
    done <<<"$engines"
    echo " Frequency    : $(jq -r '.frequency.actual // "?" | if type == "number" then round else . end' <<<"$sample") MHz"
}

show_all() {
    echo $'\e[1;34m'"🖥 GPU status$RESET"
    echo
    show_nvidia
    show_intel
}

if [[ "${1:-}" == "--once" ]]; then
    show_all
    exit 0
fi

while true; do
    # Collect first, then draw at once: the screen does not flicker.
    SCREEN=$(show_all)
    printf '\e[H\e[2J%s\n' "$SCREEN"
    sleep "$INTERVAL"
done
