#!/bin/bash
set -euo pipefail

INTERVAL=2
BAR_LENGTH=30

draw_bar() {
    local value=$1
    local length=$2
    local color=$3
    local filled=$(( value * length / 100 ))
    local empty=$(( length - filled ))
    printf "${color}%0.s█" $(seq 1 $filled)
    printf "░%.0s" $(seq 1 $empty)
    printf "\e[0m"
}

# Очистка экрана один раз
printf "\e[2J"

while true; do
    printf "\e[H"
    echo -e "\e[1;34m🖥 Live GPU Dashboard (NVIDIA + Intel iGPU, refresh every ${INTERVAL}s)\e[0m"
    echo

    # --- NVIDIA GPUs ---
    if command -v nvidia-smi &>/dev/null; then
        echo -e "\e[1;33mNVIDIA GPUs\e[0m"
        nvidia-smi --query-gpu=index,name,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw,clocks.sm,clocks.mem --format=csv,noheader,nounits | \
        while IFS=',' read -r IDX NAME GPU_UTIL MEM_USED MEM_TOTAL TEMP POWER SM_CLOCK MEM_CLOCK; do
            GPU_COLOR="\e[1;32m"
            (( GPU_UTIL>50 )) && GPU_COLOR="\e[1;33m"
            (( GPU_UTIL>80 )) && GPU_COLOR="\e[1;31m"

            MEM_PERCENT=$(( MEM_USED*100/MEM_TOTAL ))
            MEM_COLOR="\e[1;32m"
            (( MEM_PERCENT>50 )) && MEM_COLOR="\e[1;33m"
            (( MEM_PERCENT>80 )) && MEM_COLOR="\e[1;31m"

            BAR_GPU=$(draw_bar $GPU_UTIL $BAR_LENGTH $GPU_COLOR)
            BAR_MEM=$(draw_bar $MEM_PERCENT $BAR_LENGTH $MEM_COLOR)

            echo -e "\e[1;36m[GPU$IDX: $NAME]\e[0m"
            echo -e " GPU Usage   : ${GPU_COLOR}[${BAR_GPU}]\e[0m $GPU_UTIL%"
            echo -e " Memory Usage: ${MEM_COLOR}[${BAR_MEM}]\e[0m ${MEM_USED}/${MEM_TOTAL} MiB"
            echo -e " Temperature : ${TEMP}°C"
            echo -e " Power Draw  : ${POWER} W"
            echo -e " Core Clock  : ${SM_CLOCK} MHz"
            echo -e " Memory Clock: ${MEM_CLOCK} MHz"
            echo "─────────────────────────────────────────────"
        done
    else
        echo "No NVIDIA GPU detected."
    fi

    # --- Intel iGPU ---
    echo -e "\e[1;33mIntegrated GPU (Intel HD 4600)\e[0m"
    if command -v intel_gpu_top &>/dev/null; then
        JSON=$(timeout 1s intel_gpu_top -J 2>/dev/null || echo "[]")

        # Движки Render, Blitter, Video/Decoder, Video/Encoder
        for ENGINE in "Render/3D" "Blitter" "Video/Decoder" "Video/Encoder"; do
            VALUE=$(jq -r --arg eng "$ENGINE" '.[] | select(.engine==$eng) | .busy' <<< "$JSON" 2>/dev/null || echo 0)
            VALUE=${VALUE:-0}
            (( VALUE<0 )) && VALUE=0
            (( VALUE>100 )) && VALUE=100

            COLOR="\e[1;32m"
            (( VALUE>50 )) && COLOR="\e[1;33m"
            (( VALUE>80 )) && COLOR="\e[1;31m"

            echo -ne " $ENGINE Usage: "
            draw_bar $VALUE $BAR_LENGTH $COLOR
            echo " $VALUE%"
        done

        # Частота ядра
        CORE_FREQ=$(cat /sys/class/drm/card0/gt_max_freq_mhz 2>/dev/null || echo "N/A")
        echo " Core Frequency: ${CORE_FREQ} MHz"

    else
        echo " Intel iGPU tools not installed. Install with: sudo apt install intel-gpu-tools"
    fi

    echo "─────────────────────────────────────────────"
    sleep $INTERVAL
done
