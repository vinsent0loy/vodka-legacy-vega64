#!/usr/bin/env bash
set -euo pipefail

VODKA_DIR="/mnt/data/Vodka-Legacy"
XMEM_DIR="/mnt/data/AmericasLauncher/LauncherData/runners/sources/xmem"
GAME_DIR_WIN='Z:\mnt\data\GTA\Grand Theft Auto VI'
GAME_EXE_WIN='Z:\mnt\data\GTA\Grand Theft Auto VI\game_scarlett_master.exe'
VODKA_EXE_WIN="${VODKA_EXE_WIN:-Z:\mnt\data\Vodka-Legacy\vodka.exe}"

# Isolated RADV 26.3.3 (HEADROOM=640 + PRIO=2) by default; USE_EXP_MESA=0 -> system Mesa, USE_EXP_MESA=dev -> 27.0-devel
USE_EXP_MESA="${USE_EXP_MESA:-1}"
EXP_ICD_2633="$VODKA_DIR/refs/gfx9-ngg-study/bench/radeon_2633_icd.x86_64.json"
EXP_ICD_DEV="$VODKA_DIR/refs/gfx9-ngg-study/bench/radeon_exp_icd.x86_64.json"
USE_SYSTEM_MESA="${USE_SYSTEM_MESA:-1}"
if [ "$USE_EXP_MESA" = "dev" ] && [ -r "$EXP_ICD_DEV" ]; then
    export VK_DRIVER_FILES="$EXP_ICD_DEV"
    export RADV_VEGA_VRAM_HEADROOM_MB="${RADV_VEGA_VRAM_HEADROOM_MB:-640}"
    export RADV_VEGA_VRAM_PRIO="${RADV_VEGA_VRAM_PRIO:-2}"
elif [ "$USE_EXP_MESA" = "1" ] && [ -r "$EXP_ICD_2633" ]; then
    export VK_DRIVER_FILES="$EXP_ICD_2633"
    export RADV_VEGA_VRAM_HEADROOM_MB="${RADV_VEGA_VRAM_HEADROOM_MB:-640}"
    export RADV_VEGA_VRAM_PRIO="${RADV_VEGA_VRAM_PRIO:-2}"
elif [ "$USE_SYSTEM_MESA" = "1" ] && [ -r "/usr/share/vulkan/icd.d/radeon_icd.json" ]; then
    export VK_DRIVER_FILES="/usr/share/vulkan/icd.d/radeon_icd.json"
else
    export VK_DRIVER_FILES="$XMEM_DIR/deps/mesa-inst/share/vulkan/icd.d/radeon_icd.x86_64.json"
fi
export VK_ICD_FILENAMES="$VK_DRIVER_FILES"
export WINEPREFIX="$XMEM_DIR/local/prefix"
export PROTON_DIR="/mnt/data/OldWolf-rx580/vp-data/proton-vt/cachyos-11.0-20261015-slr-vt"
export WINE="$PROTON_DIR/files/bin/wine"
export WINESERVER="$PROTON_DIR/files/bin/wineserver"
export WINEDLLOVERRIDES="d3d11,d3d12,d3d12core,dxgi=n;d3dcompiler_47,xinput1_4=n,b;winemenubuilder.exe=d"
USE_EMULATE_RT="${USE_EMULATE_RT:-0}"
if [ "$USE_EMULATE_RT" = "1" ]; then
    export RADV_PERFTEST="emulate_rt"
    export VKD3D_CONFIG="descriptor_heap,no_gpu_upload_heap,dxr11"
    unset VKD3D_DISABLE_EXTENSIONS
else
    export VKD3D_CONFIG="descriptor_heap,no_gpu_upload_heap"
    export VKD3D_DISABLE_EXTENSIONS="VK_KHR_ray_tracing_pipeline,VK_KHR_ray_query,VK_KHR_acceleration_structure"
fi
export VKD3D_LOW_VRAM_SPILL_MB="${VKD3D_LOW_VRAM_SPILL_MB:-6800}"

# Default to direct native Wayland (bulletproof Alt+Tab/minimize on KDE Plasma 6)
# Set USE_GAMESCOPE=1 if you want gamescope FSR upscaling
USE_GAMESCOPE="${USE_GAMESCOPE:-0}"
if [ "${1:-}" != "prepare" ] && [ "$USE_GAMESCOPE" = "1" ] && command -v gamescope >/dev/null 2>&1; then
    export PROTON_ENABLE_WAYLAND=0
else
    export PROTON_ENABLE_WAYLAND=1
    export PROTON_ENABLE_HDR=1
    export DXVK_HDR=1
    export DISPLAY=""
fi
export PROTON_FSR4_UPGRADE=0
export MANGOHUD=0

# Keep caches, saves, and logs on /mnt/data/Vodka-Legacy
export MESA_SHADER_CACHE_DIR="$VODKA_DIR/cache/mesa"
export MESA_SHADER_CACHE_MAX_SIZE="4G"
export LARP_HOME='Z:\mnt\data\Vodka-Legacy'
export LARP_DATA_DIR='Z:\mnt\data\Vodka-Legacy\data'
export LARP_CACHE_DIR='Z:\mnt\data\Vodka-Legacy\cache'
export LARP_GAME_DIR="$GAME_DIR_WIN"
export LARP_SHADER_REPLACE='Z:\mnt\data\Vodka-Legacy\shader-replace'
export LARP_DXIL='Z:\mnt\data\Vodka-Legacy\dxil.dll'
export LARP_FSR_PATH='Z:\mnt\data\Vodka-Legacy\fsr'

mkdir -p "$VODKA_DIR/cache/mesa" "$VODKA_DIR/data" "$VODKA_DIR/logs"

if [ "${1:-}" = "--bench" ]; then
    shift
    BENCH_LABEL="${1:-run}"
    if [ $# -gt 0 ] && [[ "${1:-}" != -* ]]; then
        shift
    fi
    mkdir -p "$VODKA_DIR/logs/bench"
    BENCH_TS="$(date +%Y%m%d_%H%M%S)"
    BENCH_BASE="bench_${BENCH_LABEL}_${BENCH_TS}"
    BENCH_FILE="${BENCH_BASE}.csv"
    BENCH_LOG_OUT="$VODKA_DIR/logs/bench/${BENCH_BASE}.log"
    export LARP_BENCH_CSV="Z:\\mnt\\data\\Vodka-Legacy\\logs\\bench\\${BENCH_FILE}"
    export LARP_BENCH_CPU=1
    echo "[BENCH] Запись метрик в: $VODKA_DIR/logs/bench/$BENCH_FILE (+ .log)"
fi

# AMD RX Vega 64 (GCN5 / Wave64 / 8 GiB) isolated profile
VODKA_PROFILE="${VODKA_PROFILE:-$VODKA_DIR/profiles/gcn5-wave64-8g.env}"
if [ -r "$VODKA_PROFILE" ]; then
    # shellcheck disable=SC1090
    source "$VODKA_PROFILE"
fi

cd "$VODKA_DIR"
LOG_FILE="$VODKA_DIR/logs/last.log"

if [ "${1:-}" = "prepare" ]; then
    shift
    "$WINE" "$VODKA_EXE_WIN" prepare-shaders "$@" "$GAME_DIR_WIN" 2>&1 | tee "$VODKA_DIR/logs/prepare.log"
    exit "${PIPESTATUS[0]}"
fi

# Auto-watchdog: closes vodka.exe cleanly if 8 GB VRAM overflows or Wine hits startup heap deadlock
find_amd_vram_file() {
    local c
    for c in /sys/class/drm/card[0-9]/device; do
        if [ -r "$c/vendor" ] && [ "$(cat "$c/vendor" 2>/dev/null)" = "0x1002" ] && [ -r "$c/mem_info_vram_used" ]; then
            echo "$c/mem_info_vram_used"
            return 0
        fi
    done
    echo "/sys/class/drm/card0/device/mem_info_vram_used"
}

start_vram_watchdog() {
    local vram_file
    vram_file="$(find_amd_vram_file)"
    local low_fps_strikes=0
    local startup_stall_ticks=0
    local prev_log_sz=0
    local rendering_started=0
    sleep 8
    while true; do
        sleep 2
        local vpid
        vpid="$(ps -eo pid,args | grep -E 'vodka\.exe|gamescope.*vodka' | grep -v grep | awk '{print $1}' | tr '\n' ' ')"
        [ -z "$vpid" ] && exit 0

        local vram_mb=0
        if [ -r "$vram_file" ]; then
            vram_mb=$(( $(cat "$vram_file") / 1048576 ))
        fi

        local fps_int=99 draws_int=0
        local last_fps_line
        last_fps_line="$(grep -aE 'larp_gpu::host: [0-9]+\.[0-9]+ fps,' "$LOG_FILE" 2>/dev/null | tail -n 1 || true)"
        if [ -n "$last_fps_line" ]; then
            rendering_started=1
            fps_int="$(echo "$last_fps_line" | sed -nE 's/.*larp_gpu::host: ([0-9]+)\.[0-9]+ fps,.*/\1/p')"
            draws_int="$(echo "$last_fps_line" | sed -nE 's/.* ([0-9]+) draws\/frame.*/\1/p')"
            fps_int="${fps_int:-99}"
            draws_int="${draws_int:-0}"
        fi

        if [ "$rendering_started" -eq 0 ]; then
            local cur_log_sz
            cur_log_sz="$(stat -c%s "$LOG_FILE" 2>/dev/null || echo 0)"
            local heap_deadlock=0
            if grep -aq 'main process heap section.*wait timed out' "$LOG_FILE" 2>/dev/null; then
                heap_deadlock=1
            elif [ "$cur_log_sz" -gt 2000 ] && [ "$cur_log_sz" -eq "$prev_log_sz" ]; then
                startup_stall_ticks=$((startup_stall_ticks + 1))
                # 7 ticks * 2s = 14s without any log progress before first frame
                if [ "$startup_stall_ticks" -ge 7 ]; then
                    heap_deadlock=1
                fi
            else
                startup_stall_ticks=0
                prev_log_sz="$cur_log_sz"
            fi

            if [ "$heap_deadlock" -eq 1 ]; then
                echo "[WATCHDOG] Обнаружен стартовый дедлок Wine (ntdll/heap.c, лог замер на ${cur_log_sz} B) — закрываю зависший vodka.exe ($vpid) и сбрасываю wineserver" | tee -a "$LOG_FILE"
                touch "$HEAP_DEADLOCK_FLAG"
                command -v notify-send >/dev/null 2>&1 && notify-send "GTA VI Watchdog" "Стартовый дедлок Wine — сбрасываю wineserver и перезапускаю игру" || true
                kill -15 $vpid 2>/dev/null || true
                sleep 2
                kill -9 $vpid 2>/dev/null || true
                "$WINESERVER" -k 2>/dev/null || true
                exit 0
            fi
        fi

        if [ "$vram_mb" -ge 7950 ] && [ "$draws_int" -gt 200 ] && [ "$fps_int" -lt 6 ]; then
            low_fps_strikes=$((low_fps_strikes + 1))
        else
            low_fps_strikes=0
        fi

        if [ "$low_fps_strikes" -ge 3 ]; then
            echo "[WATCHDOG] VRAM=${vram_mb} MB, FPS=${fps_int} (draws=${draws_int}) — closing vodka.exe ($vpid) to prevent desktop freeze" | tee -a "$LOG_FILE"
            command -v notify-send >/dev/null 2>&1 && notify-send "GTA VI Watchdog" "VRAM ${vram_mb} МБ / ${fps_int} FPS — игра закрыта, чтобы не зависла система" || true
            kill -15 $vpid 2>/dev/null || true
            sleep 2
            kill -9 $vpid 2>/dev/null || true
            exit 0
        fi
    done
}

# Rotate oversized plugin log (> 512 KiB) so it doesn't grow indefinitely
if [ -f "$VODKA_DIR/plugins/protagonist-swap.log" ] && [ "$(stat -c%s "$VODKA_DIR/plugins/protagonist-swap.log" 2>/dev/null || echo 0)" -gt 524288 ]; then
    tail -n 200 "$VODKA_DIR/plugins/protagonist-swap.log" > "$VODKA_DIR/plugins/protagonist-swap.log.tmp" && \
        mv -f "$VODKA_DIR/plugins/protagonist-swap.log.tmp" "$VODKA_DIR/plugins/protagonist-swap.log"
fi

XBOX_RECENTER_PID=""
if [ -x "$VODKA_DIR/xbox-recenter.py" ] && ! pgrep -f "xbox-recenter\.py" >/dev/null 2>&1; then
    if ls /dev/input/by-id/*Microsoft*event-joystick* >/dev/null 2>&1; then
        "$VODKA_DIR/xbox-recenter.py" >"$VODKA_DIR/logs/xbox-recenter.log" 2>&1 &
        XBOX_RECENTER_PID=$!
        sleep 0.4
    fi
fi

HEAP_DEADLOCK_FLAG="$VODKA_DIR/logs/.heap-deadlock-retry"
rm -f "$HEAP_DEADLOCK_FLAG"

WATCHDOG_PID=""
trap '[ -n "$WATCHDOG_PID" ] && kill "$WATCHDOG_PID" 2>/dev/null || true; [ -n "$XBOX_RECENTER_PID" ] && kill "$XBOX_RECENTER_PID" 2>/dev/null || true; rm -f "$HEAP_DEADLOCK_FLAG"; [ -x "$VODKA_DIR/log-crash.py" ] && "$VODKA_DIR/log-crash.py" || true' EXIT

RUN_PREFIX=()
if command -v game-performance >/dev/null 2>&1; then
    RUN_PREFIX=(game-performance)
fi

MAX_START_ATTEMPTS=4
for attempt in $(seq 1 "$MAX_START_ATTEMPTS"); do
    rm -f "$HEAP_DEADLOCK_FLAG"
    start_vram_watchdog &
    WATCHDOG_PID=$!

    if [ "$USE_GAMESCOPE" = "1" ] && command -v gamescope >/dev/null 2>&1; then
        gamescope -w 1280 -h 720 -W 2560 -H 1440 -F fsr --fsr-sharpness 1 -b -- \
            "${RUN_PREFIX[@]}" "$WINE" "$VODKA_EXE_WIN" run --execute --console series-s --card-budget "${CARD_BUDGET_MB:-6650}" --stream-budget "${STREAM_BUDGET_MB:-360}" "$GAME_EXE_WIN" "$@" 2>&1 | tee "$LOG_FILE" || true
    else
        "${RUN_PREFIX[@]}" "$WINE" "$VODKA_EXE_WIN" run --execute --console series-s --card-budget "${CARD_BUDGET_MB:-6650}" --stream-budget "${STREAM_BUDGET_MB:-360}" "$GAME_EXE_WIN" "$@" 2>&1 | tee "$LOG_FILE" || true
    fi

    kill "$WATCHDOG_PID" 2>/dev/null || true
    WATCHDOG_PID=""

    if [ -f "$HEAP_DEADLOCK_FLAG" ] && [ "$attempt" -lt "$MAX_START_ATTEMPTS" ]; then
        next_attempt=$((attempt + 1))
        echo "[PLAY-VODKA] Стартовый дедлок Wine (ntdll/heap.c) — wineserver сброшен, автоперезапуск (попытка ${next_attempt}/${MAX_START_ATTEMPTS})..."
        rm -f "$HEAP_DEADLOCK_FLAG"
        sleep 2
        continue
    fi
    break
done

if [ -n "${BENCH_LOG_OUT:-}" ] && [ -f "$LOG_FILE" ]; then
    cp "$LOG_FILE" "$BENCH_LOG_OUT"
    echo "[BENCH] Лог сохранён: $BENCH_LOG_OUT"
    if [ -x "$VODKA_DIR/bench-compare.py" ] && [ -f "$VODKA_DIR/logs/bench/$BENCH_FILE" ]; then
        "$VODKA_DIR/bench-compare.py" "$VODKA_DIR/logs/bench/$BENCH_FILE" || true
    fi
fi
